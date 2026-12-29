{{ config(materialized='incremental', unique_key=['execution_date', 'name'], on_schema_change='sync_all_columns') }}

{% set execution_date %}
    select 
    	case when sum(winner_rank) > 0 then 
    		current_date
    	else (date_trunc('year', now()) - interval '1 day')::date
    	end
    from {{ this }}
    where (date_trunc('year', now()) - interval '1 day')::date = execution_date
{% endset %}

{%- set last_executed_date = dbt_utils.get_single_value(execution_date) -%}

with

matches as (
	select * from {{ ref('matches') }}
	where extract(year from date) = extract(year from '{{ last_executed_date }}'::date)
),

hosts as (
	select 
	distinct host_name, date
	from matches m
),

host_rank as (
	SELECT
	    trim(unnest(string_to_array(host_name, ','))) as player_name,
	    count(h.host_name) AS host_rank
	FROM hosts h
	GROUP BY h.host_name
),

attendances as (
	select 
	distinct player_name, date
	from matches m
),

attendance_rank as (
	SELECT
	    player_name,
	    count(h.player_name) AS attendance_rank
	FROM attendances h
	GROUP BY h.player_name
),

explorer_rank as (
	select
		player_name,
		count(distinct game_name) as explorer_rank
	from {{ ref('games_played_per_player') }}
	where extract(year from date) = extract(year from '{{ last_executed_date }}'::date)
	group by player_name
),

distinct_sommeliers as (
	select distinct
		game_owner,
		novelty_score,
		game_name
	from matches
),

sommelier_players AS (
    SELECT
        TRIM(UNNEST(STRING_TO_ARRAY(game_owner, ','))) AS player_name,
        novelty_score,
		game_name
    FROM distinct_sommeliers
),

sommelier_rank as (
	SELECT
		player_name,
		round(sum(novelty_score),2) as sommelier_rank
	FROM sommelier_players
	GROUP BY player_name
),

ranked_matches as (
	select * from matches where rank is not null
),
players as (select * from {{ ref('players') }}),
games_per_player as (select player as player_name, cast(count(game) as numeric) as total_games from {{ ref('games_per_player') }} group by player),




matches_per_player as (
	select 
        player_name as name, 
        count(1) as total_matches
	from ranked_matches m
	group by player_name
	having count(1) >= 10
),

base_rank as (
	select
		m.player_name,
		m.match_id,
		m.rank,
		m.inverse_rank,
		m.dense_rank,
		m.weighted_rank,
		m.score,
		m.date,
		mpp.total_matches
	from ranked_matches m
	join matches_per_player mpp on m.player_name = mpp.name
),

sessions_with_my_game as (

	select
		m.game_owner as player_name,
		count(m.date) as session_with_my_game
	from (
		select distinct
			string_to_table(game_owner, ', ') as game_owner,
			date
		from matches m
	) m
	group by m.game_owner
),


tmp_players_rank as (
	select
		br.player_name,
		round(avg(inverse_rank - 1), 2) as opponent_rank,
		round(avg(weighted_rank), 2) as weighted_rank,
		round(avg(case when rank = 1 then 1 else 0 end) * 100, 2) as winner_rank,
		round(avg(case when inverse_rank = 1 then 1 else 0 end) * 100, 2) as loser_rank,
		round(avg(case when dense_rank = 2 then 1 else 0 end) * 100, 2) as vice_rank,
		round(max(swmg.session_with_my_game)/count(distinct date)::numeric * 100, 2) as session_with_players_game_in_percentage
	from base_rank br
	left join sessions_with_my_game swmg on br.player_name = swmg.player_name
	group by br.player_name
),

final as (
	select distinct
		p.name,
		coalesce(tpr.winner_rank, 0) as winner_rank,
		coalesce(tpr.loser_rank, 0) as loser_rank,
		coalesce(tpr.vice_rank, 0) as vice_rank,
		coalesce(tpr.weighted_rank, 0) as weighted_rank,
		coalesce(gpp.total_games, 0) as total_games,
		coalesce(tpr.session_with_players_game_in_percentage, 0) as session_with_players_game_in_percentage,
		coalesce(tpr.opponent_rank, 0) as opponent_rank,
		coalesce(hr.host_rank, 0) as host_rank,
		coalesce(ar.attendance_rank, 0) as attendance_rank,
		coalesce(er.explorer_rank, 0) as explorer_rank,
		coalesce(sr.sommelier_rank, 0) as sommelier_rank,
		date(now()) as execution_date
	from players p
	left join tmp_players_rank tpr on p.name = tpr.player_name
	left join games_per_player gpp on p.name = gpp.player_name
	left join host_rank hr on p.name = hr.player_name
	left join attendance_rank ar on p.name = ar.player_name
	left join explorer_rank er on p.name = er.player_name
	left join sommelier_rank sr on p.name = sr.player_name
	where p.membership = 'M'
)

select * from final