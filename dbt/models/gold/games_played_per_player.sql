with

players as (select * from {{ ref('players') }}),
matches as (select * from {{ ref('matches') }}),

final as (
    select distinct
        m.player_name,
        m.game_name,
        m.date,
        coalesce(p.membership, 'G') as membership
    from matches m
    left join players p on p.name = m.player_name
)

select * from final