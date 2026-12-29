WITH 

PLAYERS AS (SELECT * FROM {{ ref('players') }} ORDER BY name),
MATCHES AS (SELECT * FROM {{ ref('matches') }}),

only_guests_matches AS (
	SELECT 
		 A."date"
		,A.match_id
		,A.player_name
	FROM matches A
	WHERE A.player_name in ( SELECT name FROM PLAYERS WHERE membership = 'G' )
),

session_groups as (
	select
		 STRING_AGG(m.player_name, ', ' ORDER BY m.player_name) as group_name
		,m.date
		,m.match_id
	from MATCHES m
	where m.match_id not in (select match_id from only_guests_matches)
	group by m.date, m.match_id
	
)

select distinct
	 group_name::varchar
	,date::date
from session_groups