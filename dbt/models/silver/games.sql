{% set GAME_AVG_QRY %}
select ROUND(AVG("WEIGHT"::NUMERIC), 2) from {{ source('bronze', 'GAMES') }}
{% endset %}

{%- set GAME_AVG = dbt_utils.get_single_value(GAME_AVG_QRY) -%}

WITH 

MATCHES AS (
    SELECT DISTINCT 
        "date"::DATE, 
        "game_name"::VARCHAR, 
        ROW_NUMBER() OVER(PARTITION BY game_name ORDER BY DATE DESC) AS RN 
        FROM {{ source('bronze', 'MATCHES') }}
),

LAST_PLAYED_GAMES AS (
    SELECT * FROM MATCHES WHERE RN = 1  
),

GAMES AS (
    SELECT
        "ID"::INTEGER AS ID,
        "NAME"::VARCHAR AS NAME,
        "GAME_TYPE"::CHAR AS GAME_TYPE,
        "LUDOPEDIA_URL"::VARCHAR AS LUDOPEDIA_URL,
        "BGG_URL"::VARCHAR AS BGG_URL,
        "MIN_AGE"::INTEGER AS MIN_AGE,
        "PLAYING_TIME"::INTEGER AS PLAYING_TIME_MIN,
        "MIN_PLAYERS"::INTEGER AS MIN_PLAYERS,
        "MAX_PLAYERS"::INTEGER AS MAX_PLAYERS,
        LPG."date" AS LST_DT_PLAYED,
        "WEIGHT"::FLOAT AS WEIGHT,
        "MIN_BEST_PLAYERS"::INTEGER AS MIN_BEST_PLAYERS,
        "MAX_BEST_PLAYERS"::INTEGER AS MAX_BEST_PLAYERS
    FROM {{ source('bronze', 'GAMES') }} G
    LEFT JOIN LAST_PLAYED_GAMES LPG ON G."NAME" = LPG."game_name" 
),

STEP_0 as (
    SELECT 
        G.*,
        (G."playing_time_min" * 2)::INTEGER AS PLAYING_TIME_REAL_MIN,
        --(CURRENT_DATE - G."lst_dt_played")::INTEGER AS DAYS_SINCE_LST_PLAYED,
        ((G."min_best_players" + G."max_best_players")/2)::INTEGER AS BEST_PLAYERS_QTY
    FROM GAMES G
),

FINAL AS (
    select 
     g.*,
     (PLAYING_TIME_REAL_MIN::float/60)*'1 hour'::interval as PLAYING_TIME_REAL_HR
     from STEP_0 g
)

SELECT * FROM FINAL