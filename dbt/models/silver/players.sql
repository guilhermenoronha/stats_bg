WITH 

    PLAYERS AS (SELECT * FROM {{source('bronze', 'PLAYERS')}}),
    
    MATCHES AS (
        SELECT 
            *
            FROM (
                SELECT
                    *,
                    ROW_NUMBER() OVER(PARTITION BY player_name ORDER BY DATE DESC) as rn
                FROM {{ ref("matches") }}
            )
            WHERE rn = 1
    ),

    FINAL AS(
        SELECT
            COALESCE(p."NAME"::VARCHAR, m.player_name) AS NAME,
            p."LUDOPEDIA_NICKNAME"::VARCHAR AS LUDOPEDIA_NICKNAME,
            COALESCE(p."MEMBERSHIP"::CHAR, 'G') AS MEMBERSHIP,
            p."ID"::INTEGER AS ID,
            m."date"::DATE AS LAST_ATTENDED_DATE
        FROM PLAYERS p
        FULL JOIN MATCHES m on p."NAME" = m.player_name
    )

    SELECT * FROM FINAL