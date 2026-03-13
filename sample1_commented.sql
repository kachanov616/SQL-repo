
-- =============================================
-- ETL SCRIPT: Product Metrics Aggregation
-- ---------------------------------------------
-- This script calculates user engagement metrics
-- (DAU, WAU, MAU, retention, session activity,
-- playlist creation metrics) and writes them into
-- a DWH table (table1). After that, the metrics
-- are transformed into a long-format table (table2)
-- for easier analytics and visualization.
-- =============================================

insert into table1 (
    dau_metric                      -- Daily Active Users
    , wau_metric                    -- Weekly Active Users
    , mau_metric                    -- Monthly Active Users
    , retention_week2week_metric    -- Retention from previous week to current week
    , retention_month2month_metric  -- Retention from previous month to current month
    , weekly_active_days_cnt_metric -- Avg number of active days per user per week
    , weekly_active_sessions_cnt_metric -- Avg number of sessions per user per week
    , weekly_total_new_pl_cnt_metric -- Number of playlists created during the week
    , weekly_deleted_pl_perc_metric -- Percentage of deleted playlists
    , weekly_average_new_pl_cnt_metric -- Avg number of playlists created per active user
    , point                         -- UI entry point / product section
    , create_date_dwh
    , update_date_dwh
    , partition_date_dwh
)

-- =============================================
-- CTE: base_data
-- Collects raw user activity and session info
-- =============================================
with base_data as (
	select
		cs."day",
		cs.user_id_orig,
		s.session_id_hash,

        -- Mapping screen sections to logical product points
		case 
            when cs.screen_section = 'B_S' then 'main'
			when cs.screen_section = 'C_S' then 'section'
			when cs.screen_section = 'D_S' then 'S'
		end as point,

        -- Activity flags for different time windows
		case when cs."day" = date('{{ ds }}') then 1 else 0 end as is_today,
		case when cs."day" between date('{{ ds }}') - interval '6' day and date('{{ ds }}') then 1 else 0 end as is_week1,
		case when cs."day" between date('{{ ds }}') - interval '13' day and date('{{ ds }}') - interval '7' day then 1 else 0 end as is_week2,
		case when cs."day" between date('{{ ds }}') - interval '27' day and date('{{ ds }}') then 1 else 0 end as is_month1,
		case when cs."day" between date('{{ ds }}') - interval '55' day and date('{{ ds }}') - interval '28' day then 1 else 0 end as is_month2

	from source cs

    -- Joining session data to events
	left join (
		select
            -- Normalize timestamp precision
			case when length(cast(session_start_ts as varchar)) = 13 
                then cast(session_start_ts*1000 as bigint) 
                else cast(session_start_ts as bigint) 
            end as session_start_ts,

			case when length(cast(session_end_ts as varchar)) = 13 
                then cast(session_end_ts*1000 as bigint) 
                else cast(session_end_ts as bigint) 
            end as session_end_ts,

			app_instance_orig,
			session_id_hash
		from source2

        -- Load sessions covering the largest required time window
		where session_start_day between (date('{{ ds }}') - interval '56' day) and date('{{ ds }}')
	) s
	on cs.app_instance_orig = s.app_instance_orig
	and cs.timestamp between s.session_start_ts and s.session_end_ts

	where cs."day" between (date('{{ ds }}') - interval '55' day) and date('{{ ds }}')
	and cs.app = '1'

    -- Filtering relevant UI events only
	and (
        	(cs.screen_section = 'C_S' and cs.element_name = 'pl_creation_options')
        	or
        	(cs.screen_section = 'B_S' and (cs.element_name = 'g_fi' or cs.element_name ='g_rp'))
        	or
        	(cs.screen_type = 'S')
        )

    -- Ignore invalid release tags
	and try(regexp_extract(cs.app_release, '[-A-Za-z]+$')) is null

	and cs.os in ('ANDROID','IOS')
	and s.session_id_hash is not null
	and cs.user_id_orig is not null
)

-- =============================================
-- CTE: user_periods
-- Defines whether a user was active in each period
-- =============================================
, user_periods as (
	select
		user_id_orig,
		point,
		max(is_today) as in_today,
		max(is_week1) as in_week1,
		max(is_week2) as in_week2,
		max(is_month1) as in_month1,
		max(is_month2) as in_month2
	from base_data
	group by 1,2
)

-- =============================================
-- CTE: all_metrics
-- Calculates engagement metrics (DAU/WAU/MAU etc.)
-- =============================================
, all_metrics as (
	select
		coalesce(bd.point, 'Other') as point,

        -- Unique users in different time windows
		count(distinct case when is_today = 1 then bd.user_id_orig end) as dau_metric,
		count(distinct case when is_week1 = 1 then bd.user_id_orig end) as wau_metric,
		count(distinct case when is_month1 = 1 then bd.user_id_orig end) as mau_metric,

        -- Retention metrics
		coalesce(sum(case when up.in_week1 = 1 and up.in_week2 = 1 then 1 else 0 end) * 1.0 / nullif(sum(up.in_week2), 0), 0) as retention_week2week_metric,
		coalesce(sum(case when up.in_month1 = 1 and up.in_month2 = 1 then 1 else 0 end) * 1.0 / nullif(sum(up.in_month2), 0), 0) as retention_month2month_metric,

        -- Average activity metrics
		coalesce(count(distinct case when is_week1 = 1 then cast(bd."day" as varchar) || bd.user_id_orig end) * 1.0 / nullif(count(distinct case when is_week1 = 1 then bd.user_id_orig end), 0), 0) as weekly_active_days_cnt_metric,
		coalesce(count(distinct case when is_week1 = 1 then bd.session_id_hash end) * 1.0 / nullif(count(distinct case when is_week1 = 1 then bd.user_id_orig end), 0), 0) as weekly_active_sessions_cnt_metric

	from base_data bd
	left join user_periods up 
        on bd.user_id_orig = up.user_id_orig 
        and bd.point = up.point

	group by coalesce(bd.point, 'Other')
)

-- =============================================
-- Final metrics insertion
-- =============================================
select * from all_metrics;
