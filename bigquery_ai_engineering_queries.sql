-- =====================================================================
-- SyncFlow AI-Powered Engineering Intelligence Platform
-- BigQuery AI Queries for Linear Project Management Analytics
-- =====================================================================

-- Use these queries with your existing Linear data in BigQuery
-- Replace `your_project.syncflow_engineering_complete` with your actual dataset

-- =====================================================================
-- 1. EXECUTIVE ENGINEERING SUMMARIES WITH ML.GENERATE_TEXT
-- =====================================================================

-- Generate executive summary of engineering performance and customer health
CREATE OR REPLACE VIEW `syncflow_ai.executive_engineering_summary` AS
SELECT
  ML.GENERATE_TEXT(
    MODEL `your_project.your_dataset.text_bison_model`,
    (
      SELECT CONCAT(
        'Generate an executive summary for SyncFlow engineering performance: ',
        'Total Issues: ', COUNT(*), '; ',
        'Enterprise Issues: ', SUM(CASE WHEN source_type = 'Enterprise' THEN 1 ELSE 0 END), '; ',
        'Professional Issues: ', SUM(CASE WHEN source_type = 'Professional' THEN 1 ELSE 0 END), '; ',
        'Community Issues: ', SUM(CASE WHEN source_type = 'Community' THEN 1 ELSE 0 END), '; ',
        'Revenue at Risk: $', ROUND(SUM(COALESCE(revenue_impact, 0)), 0), '; ',
        'Open Customer Issues: ', SUM(CASE WHEN source_type IN ('Enterprise', 'Professional') AND state_name != 'Done' THEN 1 ELSE 0 END), '; ',
        'Average Resolution Time: ', ROUND(AVG(CASE WHEN completed_at IS NOT NULL THEN DATE_DIFF(completed_at, created_at, DAY) END), 1), ' days. ',
        'Provide strategic insights on engineering velocity, customer health, and revenue protection. ',
        'Include recommendations for capacity planning and customer success priorities.'
      ) AS prompt
      FROM `your_project.syncflow_engineering_complete.issues`
      WHERE created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)
    ),
    STRUCT(
      0.2 AS temperature,
      1024 AS max_output_tokens,
      TRUE AS flatten_json_output
    )
  ) AS executive_summary,
  CURRENT_TIMESTAMP() AS generated_at;

-- Generate customer-specific health reports
CREATE OR REPLACE VIEW `syncflow_ai.customer_health_reports` AS
SELECT
  customer_name,
  customer_tier,
  ML.GENERATE_TEXT(
    MODEL `your_project.your_dataset.text_bison_model`,
    (
      SELECT CONCAT(
        'Analyze customer health for ', customer_name, ' (', customer_tier, ' tier): ',
        'Open Issues: ', COUNT(CASE WHEN state_name != 'Done' THEN 1 END), '; ',
        'Total Revenue Impact: $', ROUND(SUM(COALESCE(revenue_impact, 0)), 0), '; ',
        'Average Issue Age: ', ROUND(AVG(DATE_DIFF(CURRENT_DATE(), created_at, DAY)), 1), ' days; ',
        'Resolution Rate: ', ROUND(100.0 * COUNT(CASE WHEN state_name = 'Done' THEN 1 END) / COUNT(*), 1), '%. ',
        'Assess customer health status and provide specific recommendations for account management. ',
        'Identify churn risk factors and suggest retention strategies.'
      ) AS prompt
      FROM `your_project.syncflow_engineering_complete.issues` AS issues_inner
      WHERE issues_inner.customer_name = issues.customer_name
        AND issues_inner.customer_tier = issues.customer_tier
    ),
    STRUCT(0.3 AS temperature, 512 AS max_output_tokens)
  ) AS customer_health_analysis,
  COUNT(*) as total_issues,
  SUM(CASE WHEN state_name != 'Done' THEN 1 ELSE 0 END) as open_issues,
  SUM(COALESCE(revenue_impact, 0)) as total_revenue_impact,
  CURRENT_TIMESTAMP() AS generated_at
FROM `your_project.syncflow_engineering_complete.issues` issues
WHERE customer_name IS NOT NULL
  AND customer_tier IN ('Enterprise', 'Professional')
GROUP BY customer_name, customer_tier;

-- Generate team performance insights
CREATE OR REPLACE VIEW `syncflow_ai.team_performance_insights` AS
SELECT
  assignee_name,
  ML.GENERATE_TEXT(
    MODEL `your_project.your_dataset.text_bison_model`,
    (
      SELECT CONCAT(
        'Analyze engineering performance for ', assignee_name, ': ',
        'Total Issues: ', COUNT(*), '; ',
        'Completion Rate: ', ROUND(100.0 * COUNT(CASE WHEN state_name = 'Done' THEN 1 END) / COUNT(*), 1), '%; ',
        'Average Resolution Time: ', ROUND(AVG(CASE WHEN completed_at IS NOT NULL THEN DATE_DIFF(completed_at, created_at, DAY) END), 1), ' days; ',
        'Customer Issues: ', COUNT(CASE WHEN source_type IN ('Enterprise', 'Professional') THEN 1 END), '; ',
        'Community Issues: ', COUNT(CASE WHEN source_type = 'Community' THEN 1 END), '. ',
        'Evaluate workload balance, performance trends, and capacity for additional work. ',
        'Suggest areas for improvement and recognition opportunities.'
      ) AS prompt
      FROM `your_project.syncflow_engineering_complete.issues` AS team_issues
      WHERE team_issues.assignee_name = issues.assignee_name
        AND team_issues.created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY)
    ),
    STRUCT(0.2 AS temperature, 400 AS max_output_tokens)
  ) AS performance_analysis,
  COUNT(*) as total_assigned,
  COUNT(CASE WHEN state_name = 'Done' THEN 1 END) as completed_issues,
  ROUND(AVG(CASE WHEN completed_at IS NOT NULL THEN DATE_DIFF(completed_at, created_at, DAY) END), 1) as avg_resolution_days,
  CURRENT_TIMESTAMP() AS generated_at
FROM `your_project.syncflow_engineering_complete.issues` issues
WHERE assignee_name IS NOT NULL
  AND created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY)
GROUP BY assignee_name;

-- =====================================================================
-- 2. CUSTOMER RISK ASSESSMENT WITH AI.GENERATE_BOOL
-- =====================================================================

-- Identify customers at high churn risk
CREATE OR REPLACE VIEW `syncflow_ai.customer_churn_risk` AS
SELECT
  customer_name,
  customer_tier,
  ML.GENERATE_BOOL(
    MODEL `your_project.your_dataset.text_bison_model`,
    CONCAT(
      'Is this customer at HIGH RISK of churning based on their issue profile? ',
      'Customer: ', COALESCE(customer_name, 'Unknown'), ' (', COALESCE(customer_tier, 'Unknown'), '); ',
      'Open Issues: ', CAST(open_issues AS STRING), '; ',
      'Revenue at Risk: $', CAST(total_revenue_impact AS STRING), '; ',
      'Average Issue Age: ', CAST(avg_issue_age_days AS STRING), ' days; ',
      'No Recent Resolution: ', CASE WHEN days_since_last_resolution > 30 THEN 'YES' ELSE 'NO' END, '; ',
      'High Revenue Impact: ', CASE WHEN total_revenue_impact > 10000 THEN 'YES' ELSE 'NO' END, '. ',
      'Consider factors: unresolved issues, revenue impact, response time, and communication gaps. ',
      'Return TRUE if high churn risk, FALSE otherwise.'
    ),
    STRUCT(0.1 AS temperature)
  ) AS is_high_churn_risk,
  open_issues,
  total_revenue_impact,
  avg_issue_age_days,
  days_since_last_resolution,
  CURRENT_TIMESTAMP() AS assessed_at
FROM (
  SELECT
    customer_name,
    customer_tier,
    COUNT(CASE WHEN state_name != 'Done' THEN 1 END) as open_issues,
    SUM(COALESCE(revenue_impact, 0)) as total_revenue_impact,
    AVG(DATE_DIFF(CURRENT_DATE(), created_at, DAY)) as avg_issue_age_days,
    COALESCE(DATE_DIFF(CURRENT_DATE(), MAX(CASE WHEN state_name = 'Done' THEN completed_at END), DAY), 999) as days_since_last_resolution
  FROM `your_project.syncflow_engineering_complete.issues`
  WHERE customer_name IS NOT NULL
    AND customer_tier IN ('Enterprise', 'Professional')
  GROUP BY customer_name, customer_tier
) customer_metrics;

-- Identify issues requiring immediate escalation
CREATE OR REPLACE VIEW `syncflow_ai.escalation_priority` AS
SELECT
  id,
  title,
  customer_name,
  assignee_name,
  ML.GENERATE_BOOL(
    MODEL `your_project.your_dataset.text_bison_model`,
    CONCAT(
      'Does this issue require IMMEDIATE ESCALATION to leadership? ',
      'Customer: ', COALESCE(customer_name, 'Community'), ' (', COALESCE(source_type, 'Unknown'), '); ',
      'Revenue Impact: $', CAST(COALESCE(revenue_impact, 0) AS STRING), '; ',
      'Issue Age: ', CAST(DATE_DIFF(CURRENT_DATE(), created_at, DAY) AS STRING), ' days; ',
      'Status: ', COALESCE(state_name, 'Unknown'), '; ',
      'Assignee: ', CASE WHEN assignee_name IS NULL THEN 'UNASSIGNED' ELSE 'Assigned' END, '; ',
      'Title: ', COALESCE(title, 'No title'), '. ',
      'Consider: high revenue impact, long resolution time, enterprise customer, unassigned status. ',
      'Return TRUE if immediate escalation needed.'
    )
  ) AS needs_escalation,
  revenue_impact,
  DATE_DIFF(CURRENT_DATE(), created_at, DAY) as issue_age_days,
  source_type,
  state_name,
  CURRENT_TIMESTAMP() AS flagged_at
FROM `your_project.syncflow_engineering_complete.issues`
WHERE state_name != 'Done'
  AND created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 180 DAY);

-- =====================================================================
-- 3. STRATEGIC RECOMMENDATIONS WITH AI.GENERATE_TABLE
-- =====================================================================

-- Generate sprint planning recommendations
SELECT *
FROM ML.GENERATE_TABLE(
  MODEL `your_project.your_dataset.text_bison_model`,
  (
    SELECT
      assignee_name,
      COUNT(*) as current_workload,
      SUM(CASE WHEN source_type IN ('Enterprise', 'Professional') THEN 1 ELSE 0 END) as customer_issues,
      SUM(CASE WHEN source_type = 'Community' THEN 1 ELSE 0 END) as community_issues,
      SUM(COALESCE(revenue_impact, 0)) as total_revenue_impact
    FROM `your_project.syncflow_engineering_complete.issues`
    WHERE state_name != 'Done'
      AND assignee_name IS NOT NULL
    GROUP BY assignee_name
  ),
  STRUCT(
    'Generate sprint planning recommendations with columns: assignee_name, recommended_capacity, priority_focus, new_assignments, workload_adjustment. Optimize for revenue protection and team balance.' AS prompt,
    'sprint_recommendations' AS table_name,
    STRUCT(
      'assignee_name' AS name, 'STRING' AS data_type
    ) AS schema
  )
);

-- Generate customer success action plan
SELECT *
FROM ML.GENERATE_TABLE(
  MODEL `your_project.your_dataset.text_bison_model`,
  (
    SELECT
      customer_name,
      customer_tier,
      COUNT(CASE WHEN state_name != 'Done' THEN 1 END) as open_issues,
      SUM(revenue_impact) as revenue_at_risk,
      MAX(DATE_DIFF(CURRENT_DATE(), created_at, DAY)) as oldest_issue_days
    FROM `your_project.syncflow_engineering_complete.issues`
    WHERE customer_tier IN ('Enterprise', 'Professional')
      AND customer_name IS NOT NULL
    GROUP BY customer_name, customer_tier
  ),
  STRUCT(
    'Generate customer success action plan with columns: customer_name, priority_level, recommended_actions, timeline, success_metrics, account_manager_notes' AS prompt,
    'customer_action_plan' AS table_name
  )
);

-- =====================================================================
-- 4. ENGINEERING CAPACITY FORECASTING WITH AI.FORECAST
-- =====================================================================

-- Create engineering velocity forecasting model
CREATE OR REPLACE MODEL `syncflow_ai.engineering_velocity_forecast`
OPTIONS(
  model_type='ARIMA_PLUS',
  time_series_timestamp_col='week',
  time_series_data_col='issues_completed',
  time_series_id_col=['assignee_name']
) AS
SELECT
  assignee_name,
  DATE_TRUNC(completed_at, WEEK) as week,
  COUNT(*) as issues_completed
FROM `your_project.syncflow_engineering_complete.issues`
WHERE completed_at IS NOT NULL
  AND assignee_name IS NOT NULL
  AND completed_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 26 WEEK)
GROUP BY assignee_name, week
HAVING issues_completed > 0
ORDER BY assignee_name, week;

-- Get 8-week engineering capacity predictions
SELECT
  assignee_name,
  forecast_timestamp as week,
  forecast_value as predicted_completions,
  confidence_interval_lower_bound,
  confidence_interval_upper_bound
FROM ML.FORECAST(
  MODEL `syncflow_ai.engineering_velocity_forecast`,
  STRUCT(8 AS horizon, 0.9 AS confidence_level)
);

-- Create customer issue volume forecasting
CREATE OR REPLACE MODEL `syncflow_ai.customer_issue_forecast`
OPTIONS(
  model_type='ARIMA_PLUS',
  time_series_timestamp_col='month',
  time_series_data_col='issue_count',
  time_series_id_col=['customer_tier']
) AS
SELECT
  customer_tier,
  DATE_TRUNC(created_at, MONTH) as month,
  COUNT(*) as issue_count
FROM `your_project.syncflow_engineering_complete.issues`
WHERE customer_tier IN ('Enterprise', 'Professional', 'Community')
  AND created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 24 MONTH)
GROUP BY customer_tier, month
ORDER BY customer_tier, month;

-- Get 6-month customer demand predictions
SELECT
  customer_tier,
  forecast_timestamp as month,
  forecast_value as predicted_issues,
  confidence_interval_lower_bound,
  confidence_interval_upper_bound
FROM ML.FORECAST(
  MODEL `syncflow_ai.customer_issue_forecast`,
  STRUCT(6 AS horizon, 0.95 AS confidence_level)
);

-- Create revenue impact forecasting
CREATE OR REPLACE MODEL `syncflow_ai.revenue_impact_forecast`
OPTIONS(
  model_type='ARIMA_PLUS',
  time_series_timestamp_col='month',
  time_series_data_col='monthly_revenue_impact'
) AS
SELECT
  DATE_TRUNC(created_at, MONTH) as month,
  SUM(COALESCE(revenue_impact, 0)) as monthly_revenue_impact
FROM `your_project.syncflow_engineering_complete.issues`
WHERE source_type IN ('Enterprise', 'Professional')
  AND created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 18 MONTH)
GROUP BY month
HAVING monthly_revenue_impact > 0
ORDER BY month;

-- Get revenue risk predictions
SELECT
  forecast_timestamp as month,
  forecast_value as predicted_revenue_impact,
  confidence_interval_lower_bound,
  confidence_interval_upper_bound
FROM ML.FORECAST(
  MODEL `syncflow_ai.revenue_impact_forecast`,
  STRUCT(4 AS horizon, 0.9 AS confidence_level)
);

-- =====================================================================
-- 5. CONSOLIDATED EXECUTIVE DASHBOARD VIEW
-- =====================================================================

-- Master executive dashboard combining all AI insights
CREATE OR REPLACE VIEW `syncflow_ai.executive_dashboard` AS
SELECT
  -- Current engineering metrics
  (SELECT COUNT(*) FROM `your_project.syncflow_engineering_complete.issues` WHERE state_name != 'Done') as total_open_issues,
  (SELECT COUNT(*) FROM `your_project.syncflow_engineering_complete.issues` WHERE source_type IN ('Enterprise', 'Professional') AND state_name != 'Done') as customer_open_issues,
  (SELECT COUNT(*) FROM `your_project.syncflow_engineering_complete.issues` WHERE source_type = 'Community' AND state_name != 'Done') as community_open_issues,
  (SELECT SUM(COALESCE(revenue_impact, 0)) FROM `your_project.syncflow_engineering_complete.issues` WHERE state_name != 'Done') as total_revenue_at_risk,

  -- AI-generated insights
  (SELECT executive_summary FROM `syncflow_ai.executive_engineering_summary` LIMIT 1) as ai_executive_summary,
  (SELECT COUNT(*) FROM `syncflow_ai.customer_churn_risk` WHERE is_high_churn_risk = TRUE) as high_risk_customers,
  (SELECT COUNT(*) FROM `syncflow_ai.escalation_priority` WHERE needs_escalation = TRUE) as issues_needing_escalation,

  -- Engineering capacity insights
  (SELECT COUNT(DISTINCT assignee_name) FROM `your_project.syncflow_engineering_complete.issues` WHERE state_name != 'Done' AND assignee_name IS NOT NULL) as active_engineers,
  (SELECT AVG(DATE_DIFF(completed_at, created_at, DAY)) FROM `your_project.syncflow_engineering_complete.issues` WHERE completed_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 30 DAY)) as avg_resolution_time_days,

  CURRENT_TIMESTAMP() as dashboard_generated_at;

-- =====================================================================
-- 6. BUSINESS INTELLIGENCE VIEWS FOR SPECIFIC USE CASES
-- =====================================================================

-- Customer health scoring
CREATE OR REPLACE VIEW `syncflow_ai.customer_health_scores` AS
WITH customer_metrics AS (
  SELECT
    customer_name,
    customer_tier,
    COUNT(*) as total_issues,
    COUNT(CASE WHEN state_name != 'Done' THEN 1 END) as open_issues,
    SUM(COALESCE(revenue_impact, 0)) as revenue_impact,
    AVG(DATE_DIFF(CURRENT_DATE(), created_at, DAY)) as avg_issue_age,
    MAX(CASE WHEN state_name = 'Done' THEN completed_at END) as last_resolution
  FROM `your_project.syncflow_engineering_complete.issues`
  WHERE customer_name IS NOT NULL
    AND customer_tier IN ('Enterprise', 'Professional')
  GROUP BY customer_name, customer_tier
)
SELECT
  *,
  CASE
    WHEN open_issues > 5 OR revenue_impact > 20000 OR avg_issue_age > 60 THEN 'HIGH_RISK'
    WHEN open_issues > 2 OR revenue_impact > 5000 OR avg_issue_age > 30 THEN 'MEDIUM_RISK'
    ELSE 'LOW_RISK'
  END as health_score,
  DATE_DIFF(CURRENT_DATE(), last_resolution, DAY) as days_since_last_resolution
FROM customer_metrics;

-- Engineering workload optimization
CREATE OR REPLACE VIEW `syncflow_ai.engineering_workload_analysis` AS
SELECT
  assignee_name,
  COUNT(*) as total_assigned,
  COUNT(CASE WHEN state_name != 'Done' THEN 1 END) as open_issues,
  COUNT(CASE WHEN source_type IN ('Enterprise', 'Professional') THEN 1 END) as customer_issues,
  COUNT(CASE WHEN source_type = 'Community' THEN 1 END) as community_issues,
  SUM(COALESCE(revenue_impact, 0)) as total_revenue_responsibility,
  ROUND(100.0 * COUNT(CASE WHEN state_name = 'Done' THEN 1 END) / COUNT(*), 1) as completion_rate,
  ROUND(AVG(CASE WHEN completed_at IS NOT NULL THEN DATE_DIFF(completed_at, created_at, DAY) END), 1) as avg_resolution_days
FROM `your_project.syncflow_engineering_complete.issues`
WHERE assignee_name IS NOT NULL
  AND created_at >= DATE_SUB(CURRENT_DATE(), INTERVAL 90 DAY)
GROUP BY assignee_name
ORDER BY total_revenue_responsibility DESC, open_issues DESC;