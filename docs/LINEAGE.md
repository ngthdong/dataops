# Data lineage

Generated from `dbt/target/manifest.json` by `scripts/lineage_diagram.py` (re-run after changing models). For the interactive graph with column-level docs run `dbt docs generate && dbt docs serve` (http://localhost:8001) or open the GitHub Pages site.

**10 source, 8 bronze, 6 silver, 7 gold, 3 monitoring, 4 exposure, 46 edges**

```mermaid
flowchart LR
  subgraph source[SOURCE]
    direction TB
    source_dbt_sqlserver_project_adventureworks_Customer["adventureworks.Customer"]:::source
    source_dbt_sqlserver_project_adventureworks_SalesOrderDetail["adventureworks.SalesOrderDetail"]:::source
    source_dbt_sqlserver_project_adventureworks_SalesOrderHeader["adventureworks.SalesOrderHeader"]:::source
    source_dbt_sqlserver_project_adventureworks_SalesTerritory["adventureworks.SalesTerritory"]:::source
    source_dbt_sqlserver_project_adventureworks_person_Person["adventureworks_person.Person"]:::source
    source_dbt_sqlserver_project_adventureworks_production_Product["adventureworks_production.Product"]:::source
    source_dbt_sqlserver_project_adventureworks_production_ProductCategory["adventureworks_production.ProductCategory"]:::source
    source_dbt_sqlserver_project_adventureworks_production_ProductSubcategory["adventureworks_production.ProductSubcategory"]:::source
    source_dbt_sqlserver_project_pipeline_audit_dbt_run_results["pipeline_audit.dbt_run_results"]:::source
    source_dbt_sqlserver_project_pipeline_audit_deployment_history["pipeline_audit.deployment_history"]:::source
  end
  subgraph bronze[BRONZE]
    direction TB
    model_dbt_sqlserver_project_brnz_customers["brnz_customers"]:::bronze
    model_dbt_sqlserver_project_brnz_order_details["brnz_order_details"]:::bronze
    model_dbt_sqlserver_project_brnz_orders["brnz_orders"]:::bronze
    model_dbt_sqlserver_project_brnz_persons["brnz_persons"]:::bronze
    model_dbt_sqlserver_project_brnz_product_categories["brnz_product_categories"]:::bronze
    model_dbt_sqlserver_project_brnz_product_subcategories["brnz_product_subcategories"]:::bronze
    model_dbt_sqlserver_project_brnz_products["brnz_products"]:::bronze
    model_dbt_sqlserver_project_brnz_territories["brnz_territories"]:::bronze
  end
  subgraph silver[SILVER]
    direction TB
    model_dbt_sqlserver_project_slvr_customer_metrics["slvr_customer_metrics"]:::silver
    model_dbt_sqlserver_project_slvr_customers["slvr_customers"]:::silver
    model_dbt_sqlserver_project_slvr_product_performance["slvr_product_performance"]:::silver
    model_dbt_sqlserver_project_slvr_products["slvr_products"]:::silver
    model_dbt_sqlserver_project_slvr_sales_orders["slvr_sales_orders"]:::silver
    model_dbt_sqlserver_project_slvr_territory_performance["slvr_territory_performance"]:::silver
  end
  subgraph gold[GOLD]
    direction TB
    model_dbt_sqlserver_project_gld_customer_analytics["gld_customer_analytics"]:::gold
    model_dbt_sqlserver_project_gld_customer_metrics["gld_customer_metrics"]:::gold
    model_dbt_sqlserver_project_gld_product_analytics["gld_product_analytics"]:::gold
    model_dbt_sqlserver_project_gld_product_performance["gld_product_performance"]:::gold
    model_dbt_sqlserver_project_gld_sale_summary_mart["gld_sale_summary_mart"]:::gold
    model_dbt_sqlserver_project_gld_sales_summary["gld_sales_summary"]:::gold
    model_dbt_sqlserver_project_gld_territory_sales["gld_territory_sales"]:::gold
  end
  subgraph monitoring[MONITORING]
    direction TB
    model_dbt_sqlserver_project_mon_deployment_history["mon_deployment_history"]:::monitoring
    model_dbt_sqlserver_project_mon_pipeline_daily_health["mon_pipeline_daily_health"]:::monitoring
    model_dbt_sqlserver_project_mon_pipeline_runs["mon_pipeline_runs"]:::monitoring
  end
  subgraph exposure[EXPOSURE]
    direction TB
    exposure_dbt_sqlserver_project_customer_segmentation_analysis["customer_segmentation_analysis"]:::exposure
    exposure_dbt_sqlserver_project_pipeline_monitoring_dashboard["pipeline_monitoring_dashboard"]:::exposure
    exposure_dbt_sqlserver_project_product_profitability_report["product_profitability_report"]:::exposure
    exposure_dbt_sqlserver_project_sales_performance_dashboard["sales_performance_dashboard"]:::exposure
  end
  model_dbt_sqlserver_project_gld_customer_analytics --> exposure_dbt_sqlserver_project_customer_segmentation_analysis
  model_dbt_sqlserver_project_gld_customer_metrics --> exposure_dbt_sqlserver_project_customer_segmentation_analysis
  model_dbt_sqlserver_project_mon_pipeline_runs --> exposure_dbt_sqlserver_project_pipeline_monitoring_dashboard
  model_dbt_sqlserver_project_mon_pipeline_daily_health --> exposure_dbt_sqlserver_project_pipeline_monitoring_dashboard
  model_dbt_sqlserver_project_mon_deployment_history --> exposure_dbt_sqlserver_project_pipeline_monitoring_dashboard
  model_dbt_sqlserver_project_gld_product_performance --> exposure_dbt_sqlserver_project_product_profitability_report
  model_dbt_sqlserver_project_gld_product_analytics --> exposure_dbt_sqlserver_project_product_profitability_report
  model_dbt_sqlserver_project_gld_sale_summary_mart --> exposure_dbt_sqlserver_project_sales_performance_dashboard
  model_dbt_sqlserver_project_gld_sales_summary --> exposure_dbt_sqlserver_project_sales_performance_dashboard
  model_dbt_sqlserver_project_gld_territory_sales --> exposure_dbt_sqlserver_project_sales_performance_dashboard
  source_dbt_sqlserver_project_adventureworks_Customer --> model_dbt_sqlserver_project_brnz_customers
  source_dbt_sqlserver_project_adventureworks_SalesOrderDetail --> model_dbt_sqlserver_project_brnz_order_details
  source_dbt_sqlserver_project_adventureworks_SalesOrderHeader --> model_dbt_sqlserver_project_brnz_orders
  source_dbt_sqlserver_project_adventureworks_person_Person --> model_dbt_sqlserver_project_brnz_persons
  source_dbt_sqlserver_project_adventureworks_production_ProductCategory --> model_dbt_sqlserver_project_brnz_product_categories
  source_dbt_sqlserver_project_adventureworks_production_ProductSubcategory --> model_dbt_sqlserver_project_brnz_product_subcategories
  source_dbt_sqlserver_project_adventureworks_production_Product --> model_dbt_sqlserver_project_brnz_products
  source_dbt_sqlserver_project_adventureworks_SalesTerritory --> model_dbt_sqlserver_project_brnz_territories
  model_dbt_sqlserver_project_slvr_customers --> model_dbt_sqlserver_project_gld_customer_analytics
  model_dbt_sqlserver_project_slvr_customer_metrics --> model_dbt_sqlserver_project_gld_customer_analytics
  model_dbt_sqlserver_project_slvr_customers --> model_dbt_sqlserver_project_gld_customer_metrics
  model_dbt_sqlserver_project_slvr_sales_orders --> model_dbt_sqlserver_project_gld_customer_metrics
  model_dbt_sqlserver_project_slvr_products --> model_dbt_sqlserver_project_gld_product_analytics
  model_dbt_sqlserver_project_slvr_product_performance --> model_dbt_sqlserver_project_gld_product_analytics
  model_dbt_sqlserver_project_slvr_products --> model_dbt_sqlserver_project_gld_product_performance
  model_dbt_sqlserver_project_slvr_sales_orders --> model_dbt_sqlserver_project_gld_product_performance
  model_dbt_sqlserver_project_slvr_sales_orders --> model_dbt_sqlserver_project_gld_sale_summary_mart
  model_dbt_sqlserver_project_slvr_sales_orders --> model_dbt_sqlserver_project_gld_sales_summary
  model_dbt_sqlserver_project_slvr_sales_orders --> model_dbt_sqlserver_project_gld_territory_sales
  model_dbt_sqlserver_project_slvr_products --> model_dbt_sqlserver_project_gld_territory_sales
  source_dbt_sqlserver_project_pipeline_audit_deployment_history --> model_dbt_sqlserver_project_mon_deployment_history
  model_dbt_sqlserver_project_mon_pipeline_runs --> model_dbt_sqlserver_project_mon_pipeline_daily_health
  source_dbt_sqlserver_project_pipeline_audit_dbt_run_results --> model_dbt_sqlserver_project_mon_pipeline_runs
  model_dbt_sqlserver_project_brnz_orders --> model_dbt_sqlserver_project_slvr_customer_metrics
  model_dbt_sqlserver_project_brnz_customers --> model_dbt_sqlserver_project_slvr_customers
  model_dbt_sqlserver_project_brnz_persons --> model_dbt_sqlserver_project_slvr_customers
  model_dbt_sqlserver_project_brnz_territories --> model_dbt_sqlserver_project_slvr_customers
  model_dbt_sqlserver_project_brnz_order_details --> model_dbt_sqlserver_project_slvr_product_performance
  model_dbt_sqlserver_project_brnz_products --> model_dbt_sqlserver_project_slvr_products
  model_dbt_sqlserver_project_brnz_product_subcategories --> model_dbt_sqlserver_project_slvr_products
  model_dbt_sqlserver_project_brnz_product_categories --> model_dbt_sqlserver_project_slvr_products
  model_dbt_sqlserver_project_brnz_orders --> model_dbt_sqlserver_project_slvr_sales_orders
  model_dbt_sqlserver_project_brnz_order_details --> model_dbt_sqlserver_project_slvr_sales_orders
  model_dbt_sqlserver_project_brnz_territories --> model_dbt_sqlserver_project_slvr_sales_orders
  model_dbt_sqlserver_project_brnz_orders --> model_dbt_sqlserver_project_slvr_territory_performance
  model_dbt_sqlserver_project_brnz_territories --> model_dbt_sqlserver_project_slvr_territory_performance
  classDef source fill:#f1f5f9,stroke:#334155
  classDef bronze fill:#fdf2e9,stroke:#b45309
  classDef silver fill:#eef2ff,stroke:#4f46e5
  classDef gold fill:#fefce8,stroke:#a16207
  classDef monitoring fill:#f0fdf4,stroke:#15803d
  classDef exposure fill:#fff7ed,stroke:#ea580c
```
