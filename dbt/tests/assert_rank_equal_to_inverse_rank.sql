with distinct_sums as
(
	select 
		match_id, 
		sum(rank) as rank_summed, 
		sum(inverse_rank) as inverse_rank_summed 
	from {{ ref("matches") }}
	where rank is not null
	group by match_id
)

select * from distinct_sums
where rank_summed != inverse_rank_summed