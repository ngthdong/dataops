# Model reference

Generated from the dbt manifest (descriptions live in each layer's `schema.yml`). For the interactive version with lineage use `dbt docs serve` (http://localhost:8001) or the GitHub Pages site.

## Bronze

| Model | Materialization | Tests | Description |
|---|---|---|---|
| [`brnz_customers`](#brnz_customers) | view | 13 | Customers from Sales.Customer (individuals and stores), one row per customer. |
| [`brnz_order_details`](#brnz_order_details) | view | 19 | Order lines from Sales.SalesOrderDetail, one row per order line. |
| [`brnz_orders`](#brnz_orders) | view | 29 | Sales order headers from Sales.SalesOrderHeader, one row per order. |
| [`brnz_persons`](#brnz_persons) | view | 10 | People from Person.Person, one row per person. |
| [`brnz_product_categories`](#brnz_product_categories) | view | 7 | Product categories from Production.ProductCategory. |
| [`brnz_product_subcategories`](#brnz_product_subcategories) | view | 8 | Product subcategories from Production.ProductSubcategory. |
| [`brnz_products`](#brnz_products) | view | 19 | Products from Production.Product, one row per product (active and discontinued). |
| [`brnz_territories`](#brnz_territories) | view | 12 | Sales territories from Sales.SalesTerritory. |

### brnz_customers

Customers from Sales.Customer (individuals and stores), one row per customer.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `Customer`
- **Tests:** 13 (equal_rowcount, min_row_count, not_in_future, not_null, relationships, singular, unique)

| Column | Description |
|---|---|
| `customer_id` | Primary key of the customer. |
| `person_id` | Person behind an individual customer (NULL for pure store accounts). |
| `store_id` | Store behind a reseller customer (NULL for individuals). |
| `territory_id` | Sales territory the customer belongs to. |
| `account_number` | Business account number (upper-cased, e.g. AW00000001). |
| `modified_date` | Last time the source row changed. |

### brnz_order_details

Order lines from Sales.SalesOrderDetail, one row per order line.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `SalesOrderDetail`
- **Tests:** 19 (accepted_range, not_in_future, not_null, positive_value, reconcile_sum, relationships, singular, unique)

| Column | Description |
|---|---|
| `order_detail_id` | Primary key of the order line. |
| `order_id` | Order the line belongs to. |
| `product_id` | Product sold on this line. |
| `special_offer_id` | Promotion applied to the line (1 = no discount). |
| `carrier_tracking_number` | Shipment tracking number, NULL when not available. |
| `quantity` | Units ordered. |
| `unit_price` | Selling price of one unit. |
| `unit_price_discount` | Discount as a fraction of the unit price (0 - 1). |
| `line_total` | Line amount = unit_price * (1 - discount) * quantity. |
| `modified_date` | Last time the source row changed. |

### brnz_orders

Sales order headers from Sales.SalesOrderHeader, one row per order.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `SalesOrderHeader`
- **Tests:** 29 (accepted_values, date_in_range, expression_is_true, min_row_count, not_in_future, not_null, positive_value, reconcile_sum, relationships, singular, unique)

| Column | Description |
|---|---|
| `order_id` | Primary key of the order (SalesOrderID). |
| `order_number` | Human-readable order number (SOxxxxx). |
| `purchase_order_number` | Customer purchase order reference (resellers only). |
| `customer_id` | Customer who placed the order. |
| `sales_person_id` | Sales person responsible (NULL for online orders). |
| `territory_id` | Territory the order was booked in. |
| `order_date` | Date the order was placed. |
| `due_date` | Date the order is due to the customer. |
| `ship_date` | Date the order was shipped (NULL if not shipped yet). |
| `status` | 1 in process, 2 approved, 3 backordered, 4 rejected, 5 shipped, 6 cancelled. |
| `online_order_flag` | 1 when the customer ordered online, 0 when through a sales person. |
| `subtotal` | Sum of the order lines, before tax and freight. |
| `tax_amount` | Tax amount. |
| `freight` | Shipping cost. |
| `total_amount` | Amount due = subtotal + tax_amount + freight. |
| `modified_date` | Last time the source row changed. |

### brnz_persons

People from Person.Person, one row per person.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `Person`
- **Tests:** 10 (accepted_values, not_in_future, not_null, relationships, unique)

| Column | Description |
|---|---|
| `person_id` | Primary key (BusinessEntityID). |
| `person_type` | SC store contact, IN individual customer, SP sales person, EM employee, VC vendor contact, GC general contact. |
| `title` | Courtesy title (Mr., Ms., ...), NULL when blank. |
| `first_name` | First name (trimmed). |
| `middle_name` | Middle name or initial, NULL when blank. |
| `last_name` | Last name (trimmed). |
| `suffix` | Name suffix (Jr., Sr., ...), NULL when blank. |
| `email_promotion` | Marketing preference: 0 no e-mail, 1 AdventureWorks only, 2 AdventureWorks and partners. |
| `modified_date` | Last time the source row changed. |

### brnz_product_categories

Product categories from Production.ProductCategory.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `ProductCategory`
- **Tests:** 7 (not_null, relationships, unique)

| Column | Description |
|---|---|
| `category_id` | Primary key of the category. |
| `category_name` | Category name (Bikes, Components, Clothing, Accessories). |
| `modified_date` | Last time the source row changed. |

### brnz_product_subcategories

Product subcategories from Production.ProductSubcategory.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `ProductSubcategory`
- **Tests:** 8 (not_null, relationships, unique)

| Column | Description |
|---|---|
| `subcategory_id` | Primary key of the subcategory. |
| `category_id` | Parent category. |
| `subcategory_name` | Subcategory name. |
| `modified_date` | Last time the source row changed. |

### brnz_products

Products from Production.Product, one row per product (active and discontinued).

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `Product`
- **Tests:** 19 (accepted_values, equal_rowcount, not_in_future, not_null, positive_value, relationships, unique)

| Column | Description |
|---|---|
| `product_id` | Primary key of the product. |
| `product_name` | Product name (trimmed). |
| `product_number` | Unique product code (upper-cased). |
| `color` | Product colour, NULL when not applicable. |
| `list_price` | Current selling price. |
| `standard_cost` | Standard cost of the product. |
| `size` | Product size, NULL when not applicable. |
| `weight` | Product weight, NULL when not applicable. |
| `subcategory_id` | Subcategory of the product (NULL for components without one). |
| `product_line` | R road, M mountain, T touring, S standard; NULL when not set. |
| `product_class` | H high, M medium, L low; NULL when not set. |
| `product_style` | W womens, M mens, U universal; NULL when not set. |
| `sell_start_date` | Date the product went on sale. |
| `sell_end_date` | Date the product stopped being sold (NULL if still sold). |
| `discontinued_date` | Date the product was discontinued (NULL if active). |
| `modified_date` | Last time the source row changed. |

### brnz_territories

Sales territories from Sales.SalesTerritory.

- **Schema (dev):** `bronze` · **materialized:** view · **tags:** bronze
- **Depends on:** `SalesTerritory`
- **Tests:** 12 (accepted_values, not_null, relationships, unique)

| Column | Description |
|---|---|
| `territory_id` | Primary key of the territory. |
| `territory_name` | Territory name (e.g. Northwest, Canada). |
| `country_region_code` | ISO country/region code (US, CA, FR, DE, AU, GB). |
| `territory_group` | Geographic group of the territory. |
| `modified_date` | Last time the source row changed. |

## Silver

| Model | Materialization | Tests | Description |
|---|---|---|---|
| [`slvr_customer_metrics`](#slvr_customer_metrics) | view | 15 | Per-customer order behaviour computed from order headers (one row per customer with orders). |
| [`slvr_customers`](#slvr_customers) | table | 18 | Conformed customer entity: brnz_customers + brnz_persons + brnz_territories. Adds customer type (Individual/Store), display name and marketing flag. |
| [`slvr_product_performance`](#slvr_product_performance) | view | 7 | Per-product sales totals computed from order lines (one row per product that sold). |
| [`slvr_products`](#slvr_products) | table | 18 | Conformed product entity: brnz_products + brnz_product_subcategories + brnz_product_categories, with unit margin and an active flag. |
| [`slvr_sales_orders`](#slvr_sales_orders) | table | 35 | Order-line grain sales fact: brnz_orders joined with brnz_order_details. Lines with a non-positive quantity or negative price are excluded. |
| [`slvr_territory_performance`](#slvr_territory_performance) | view | 9 | Per-territory order totals with territory attributes. |

### slvr_customer_metrics

Per-customer order behaviour computed from order headers (one row per customer with orders).

- **Schema (dev):** `silver` · **materialized:** view · **tags:** silver
- **Depends on:** `brnz_orders`
- **Tests:** 15 (equal_rowcount, not_in_future, not_null, positive_value, reconcile_sum, relationships, singular, unique)

| Column | Description |
|---|---|
| `customer_id` | Customer identifier. |
| `total_orders` | Number of orders placed. |
| `lifetime_value` | Sum of order totals (incl. tax and freight). |
| `avg_order_value` | Average order total. |
| `first_order_date` | Date of the first order. |
| `last_order_date` | Date of the most recent order. |
| `customer_tenure_days` | Days between first and last order. |

### slvr_customers

Conformed customer entity: brnz_customers + brnz_persons + brnz_territories. Adds customer type (Individual/Store), display name and marketing flag.

- **Schema (dev):** `silver` · **materialized:** table · **tags:** silver
- **Depends on:** `brnz_customers`, `brnz_persons`, `brnz_territories`
- **Tests:** 18 (accepted_values, equal_rowcount, not_null, relationships, unique)

| Column | Description |
|---|---|
| `customer_id` | Unique customer identifier. |
| `account_number` | Business account number. |
| `person_id` | Person behind an individual customer. |
| `store_id` | Store behind a reseller customer. |
| `customer_type` | 'Store' when the customer is a reseller, otherwise 'Individual'. |
| `first_name` | First name, 'Unknown' when the customer has no person record. |
| `last_name` | Last name, 'Unknown' when the customer has no person record. |
| `full_name` | First and last name, 'Unknown' when the customer has no person record. |
| `email_promotion` | Raw marketing preference (0, 1, 2). |
| `accepts_email_marketing` | 1 when the customer accepts any marketing e-mail. |
| `territory_id` | Territory of the customer. |
| `territory_name` | Territory name. |
| `country_region_code` | Country/region of the territory. |
| `territory_group` | Geographic group of the territory. |
| `last_modified_date` | Last change of the customer record. |

### slvr_product_performance

Per-product sales totals computed from order lines (one row per product that sold).

- **Schema (dev):** `silver` · **materialized:** view · **tags:** silver
- **Depends on:** `brnz_order_details`
- **Tests:** 7 (not_null, positive_value, reconcile_sum, relationships, unique)

| Column | Description |
|---|---|
| `product_id` | Product identifier. |
| `times_ordered` | Number of distinct orders containing the product. |
| `total_quantity_sold` | Units sold. |
| `total_revenue` | Sum of line totals. |
| `avg_selling_price` | Average unit price charged. |

### slvr_products

Conformed product entity: brnz_products + brnz_product_subcategories + brnz_product_categories, with unit margin and an active flag.

- **Schema (dev):** `silver` · **materialized:** table · **tags:** silver
- **Depends on:** `brnz_products`, `brnz_product_subcategories`, `brnz_product_categories`
- **Tests:** 18 (accepted_values, equal_rowcount, not_null, positive_value, relationships, unique)

| Column | Description |
|---|---|
| `product_id` | Unique product identifier. |
| `product_name` | Product name. |
| `product_number` | Product code. |
| `color` | Colour, 'N/A' when not applicable. |
| `standard_cost` | Standard cost. |
| `list_price` | Product list price. |
| `unit_margin` | list_price - standard_cost. |
| `size` | Size, 'N/A' when not applicable. |
| `weight` | Weight, 0 when unknown. |
| `product_line` | R, M, T, S or NULL. |
| `product_class` | H, M, L or NULL. |
| `product_style` | W, M, U or NULL. |
| `subcategory_id` | Subcategory of the product. |
| `subcategory_name` | Subcategory name, 'Uncategorized' when none. |
| `category_id` | Category of the product. |
| `category_name` | Category name, 'Uncategorized' when none. |
| `sell_start_date` | Date the product went on sale. |
| `sell_end_date` | Date the product stopped being sold. |
| `discontinued_date` | Date the product was discontinued. |
| `is_active` | 1 when the product is still sold (no sell end or discontinued date). |
| `last_modified_date` | Last change of the product record. |

### slvr_sales_orders

Order-line grain sales fact: brnz_orders joined with brnz_order_details. Lines with a non-positive quantity or negative price are excluded.

- **Schema (dev):** `silver` · **materialized:** table · **tags:** silver
- **Depends on:** `brnz_orders`, `brnz_order_details`, `brnz_territories`
- **Tests:** 35 (accepted_range, accepted_values, date_in_range, expression_is_true, not_in_future, not_null, positive_value, reconcile_sum, relationships, singular, unique, unique_combination_of_columns)

| Column | Description |
|---|---|
| `sales_order_id` | Sales order identifier. |
| `order_detail_id` | Order line identifier (primary key). |
| `sales_order_number` | Human-readable order number. |
| `purchase_order_number` | Customer purchase order reference. |
| `order_date` | Date the order was placed. |
| `due_date` | Date the order is due. |
| `ship_date` | Date the order was shipped. |
| `status` | Numeric order status (1-6). |
| `status_description` | Readable order status. |
| `order_channel` | 'Online' when ordered on the web site, otherwise 'Offline' (sales person). |
| `customer_id` | Customer who placed the order. |
| `sales_person_id` | Sales person (NULL for online orders). |
| `territory_id` | Territory of the order. |
| `territory_name` | Territory name of the order. |
| `territory_group` | Geographic group of the order territory. |
| `product_id` | Product sold. |
| `special_offer_id` | Promotion applied to the line. |
| `order_qty` | Units ordered. |
| `unit_price` | Price of one unit. |
| `unit_price_discount` | Discount fraction (0 - 1). |
| `line_total` | Net line amount. |
| `gross_amount` | unit_price * order_qty, before discount. |
| `discount_amount` | gross_amount - line_total. |
| `effective_unit_price` | line_total / order_qty. |
| `has_discount` | 1 when a discount was applied to the line. |
| `days_to_ship` | Days between order and shipment (NULL when not shipped). |

### slvr_territory_performance

Per-territory order totals with territory attributes.

- **Schema (dev):** `silver` · **materialized:** view · **tags:** silver
- **Depends on:** `brnz_orders`, `brnz_territories`
- **Tests:** 9 (not_null, positive_value, reconcile_sum, relationships, unique)

| Column | Description |
|---|---|
| `territory_id` | Territory identifier. |
| `territory_name` | Territory name. |
| `country_region_code` | Country/region code. |
| `territory_group` | North America, Europe or Pacific. |
| `total_orders` | Number of orders booked in the territory. |
| `total_revenue` | Sum of order totals. |
| `avg_order_value` | Average order total. |

## Gold

| Model | Materialization | Tests | Description |
|---|---|---|---|
| [`gld_customer_analytics`](#gld_customer_analytics) | table | 11 | Customer segmentation mart: value segment and loyalty type for every customer with orders. |
| [`gld_customer_metrics`](#gld_customer_metrics) | table | 12 | Customer 360 mart: one row per customer (including customers without orders) with order KPIs. |
| [`gld_product_analytics`](#gld_product_analytics) | table | 7 | Product ranking mart: every product with sales totals and a performance tier. |
| [`gld_product_performance`](#gld_product_performance) | table | 5 | Product profitability mart: revenue, profit and margin per product. |
| [`gld_sale_summary_mart`](#gld_sale_summary_mart) | table | 10 | Sales summary mart: daily revenue, running total and year-over-year growth. |
| [`gld_sales_summary`](#gld_sales_summary) | table | 9 | Daily sales KPI mart: orders, customers, revenue and channel split per day. |
| [`gld_territory_sales`](#gld_territory_sales) | table | 10 | Monthly sales by territory and product category for regional reporting. |

### gld_customer_analytics

Customer segmentation mart: value segment and loyalty type for every customer with orders.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_customers`, `slvr_customer_metrics`
- **Tests:** 11 (accepted_values, equal_rowcount, not_null, positive_value, singular, unique)

| Column | Description |
|---|---|
| `customer_id` | Unique customer identifier. |
| `full_name` | Customer name. |
| `account_type` | Individual or Store. |
| `territory_id` | Territory of the customer. |
| `territory_name` | Territory name. |
| `total_orders` | Number of orders. |
| `lifetime_value` | Sum of order totals (incl. tax and freight). |
| `avg_order_value` | Average order total. |
| `first_order_date` | First order date. |
| `last_order_date` | Latest order date. |
| `customer_tenure_days` | Days between first and last order. |
| `customer_segment` | High Value (>= high_value_customer_threshold), Medium Value (>= medium threshold), Low Value. |
| `customer_type` | Loyal (tenure >= 365 days), Regular (>= 180), New. |

### gld_customer_metrics

Customer 360 mart: one row per customer (including customers without orders) with order KPIs.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_customers`, `slvr_sales_orders`
- **Tests:** 12 (accepted_values, equal_rowcount, not_in_future, not_null, positive_value, reconcile_sum, relationships, unique)

| Column | Description |
|---|---|
| `customer_id` | Unique customer identifier. |
| `full_name` | Customer name. |
| `customer_type` | Individual or Store. |
| `territory_id` | Territory of the customer. |
| `territory_name` | Territory name. |
| `total_orders` | Number of orders placed (0 when none). |
| `total_revenue` | Sum of order line totals (0 when none). |
| `avg_order_value` | total_revenue / total_orders. |
| `total_items_purchased` | Units bought. |
| `first_order_date` | First order date (NULL when no orders). |
| `last_order_date` | Latest order date (NULL when no orders). |
| `orders_with_discount` | Orders containing at least one discounted line. |

### gld_product_analytics

Product ranking mart: every product with sales totals and a performance tier.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_products`, `slvr_product_performance`
- **Tests:** 7 (accepted_values, equal_rowcount, not_null, positive_value, unique)

| Column | Description |
|---|---|
| `product_id` | Unique product identifier. |
| `product_name` | Product name. |
| `product_number` | Product code. |
| `category_name` | Product category. |
| `subcategory_name` | Product subcategory. |
| `color` | Colour. |
| `list_price` | List price. |
| `is_active` | 1 when the product is still sold. |
| `times_ordered` | Orders containing the product. |
| `total_quantity_sold` | Units sold. |
| `total_revenue` | Revenue (0 when never sold). |
| `avg_selling_price` | Average unit price charged. |
| `product_performance` | Top Seller (>= 100k), Good Seller (>= 50k), Low Seller (> 0), No Sales. |

### gld_product_performance

Product profitability mart: revenue, profit and margin per product.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_products`, `slvr_sales_orders`
- **Tests:** 5 (accepted_range, not_null, reconcile_sum, unique)

| Column | Description |
|---|---|
| `product_id` | Unique product identifier. |
| `product_name` | Product name. |
| `category_name` | Product category. |
| `subcategory_name` | Product subcategory. |
| `color` | Colour. |
| `list_price` | List price. |
| `standard_cost` | Standard cost. |
| `total_orders` | Orders containing the product. |
| `total_quantity_sold` | Units sold. |
| `total_revenue` | Total revenue generated by the product. |
| `avg_selling_price` | Average unit price charged. |
| `total_profit` | total_revenue - units sold * standard_cost. |
| `profit_margin_pct` | Profit margin percentage (0 when no revenue). |

### gld_sale_summary_mart

Sales summary mart: daily revenue, running total and year-over-year growth.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_sales_orders`
- **Tests:** 10 (not_null, positive_value, reconcile_sum, singular, unique)

| Column | Description |
|---|---|
| `order_date` | Date of orders (one row per day). |
| `daily_revenue` | Sum of order line totals for the day. |
| `daily_orders` | Number of distinct orders placed that day. |
| `running_total_revenue` | Cumulative revenue from the first order date up to this date. |
| `yoy_growth_pct` | Percent change in daily revenue vs the same date one year earlier (NULL when no sales that day last year). |

### gld_sales_summary

Daily sales KPI mart: orders, customers, revenue and channel split per day.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_sales_orders`
- **Tests:** 9 (expression_is_true, not_in_future, not_null, positive_value, reconcile_sum, unique)

| Column | Description |
|---|---|
| `order_date` | Date of orders (one row per day). |
| `total_orders` | Distinct orders that day. |
| `unique_customers` | Distinct customers who ordered that day. |
| `total_items_sold` | Units sold that day. |
| `total_revenue` | Total revenue for the day. |
| `avg_order_value` | total_revenue / total_orders. |
| `online_orders` | Distinct online orders. |
| `offline_orders` | Distinct offline (sales person) orders. |
| `discounted_revenue` | Revenue from discounted lines. |

### gld_territory_sales

Monthly sales by territory and product category for regional reporting.

- **Schema (dev):** `gold` · **materialized:** table · **tags:** gold
- **Depends on:** `slvr_sales_orders`, `slvr_products`
- **Tests:** 10 (not_in_future, not_null, positive_value, reconcile_sum, relationships, unique_combination_of_columns)

| Column | Description |
|---|---|
| `order_month` | First day of the order month. |
| `territory_id` | Territory of the orders. |
| `territory_name` | Territory name. |
| `territory_group` | North America, Europe or Pacific. |
| `category_name` | Product category. |
| `total_orders` | Distinct orders. |
| `unique_customers` | Distinct customers. |
| `total_quantity` | Units sold. |
| `total_revenue` | Revenue (order line totals). |
| `total_discount` | Discount granted. |

## Monitoring

| Model | Materialization | Tests | Description |
|---|---|---|---|
| [`mon_deployment_history`](#mon_deployment_history) | view | 3 | One row per deployment with final status and duration (from <env>audit.deployment_history). |
| [`mon_pipeline_daily_health`](#mon_pipeline_daily_health) | view | 2 | Daily runs, success rate and failed nodes per environment. |
| [`mon_pipeline_runs`](#mon_pipeline_runs) | view | 3 | One row per dbt invocation with node counts, failures and duration (from <env>audit.dbt_run_results). |

### mon_deployment_history

One row per deployment with final status and duration (from <env>audit.deployment_history).

- **Schema (dev):** `monitoring` · **materialized:** view · **tags:** monitoring
- **Depends on:** `deployment_history`
- **Tests:** 3 (accepted_values, not_null, unique)

| Column | Description |
|---|---|
| `deployment_id` | Deployment identifier (GitHub run id or local timestamp). |
| `environment` | Target environment. |
| `git_sha` | Commit deployed. |
| `git_ref` | Branch or tag deployed. |
| `triggered_by` | Who/what triggered the deployment. |
| `started_at` | First event time. |
| `finished_at` | Last event time. |
| `duration_s` | Deployment duration in seconds. |
| `final_status` | success, failed, rolled_back or in_progress. |

### mon_pipeline_daily_health

Daily runs, success rate and failed nodes per environment.

- **Schema (dev):** `monitoring` · **materialized:** view · **tags:** monitoring
- **Depends on:** `mon_pipeline_runs`
- **Tests:** 2 (accepted_range, unique_combination_of_columns)

| Column | Description |
|---|---|
| `run_date` | Day of the runs. |
| `target_name` | dbt target. |
| `total_runs` | Invocations that day. |
| `successful_runs` | Invocations without failures. |
| `failed_runs` | Invocations with at least one failure. |
| `success_rate_pct` | successful_runs / total_runs * 100. |
| `failed_nodes` | Failed models/tests that day. |
| `avg_execution_time_s` | Average invocation duration. |

### mon_pipeline_runs

One row per dbt invocation with node counts, failures and duration (from <env>audit.dbt_run_results).

- **Schema (dev):** `monitoring` · **materialized:** view · **tags:** monitoring
- **Depends on:** `dbt_run_results`
- **Tests:** 3 (accepted_values, not_null, unique)

| Column | Description |
|---|---|
| `invocation_id` | dbt invocation identifier. |
| `run_started_at` | When the invocation started (UTC). |
| `run_logged_at` | When the results were written. |
| `target_name` | dbt target (dev, ci, prod). |
| `dbt_command` | run, test, build, seed or snapshot. |
| `git_sha` | Commit deployed (GIT_SHA), 'local' for manual runs. |
| `triggered_by` | airflow, github-actions, deploy-script or manual. |
| `nodes_executed` | Models/tests executed. |
| `nodes_succeeded` | Nodes that succeeded or passed. |
| `nodes_warned` | Nodes that warned. |
| `nodes_failed` | Nodes that errored or failed. |
| `nodes_skipped` | Nodes skipped because an upstream node failed. |
| `total_execution_time_s` | Sum of node execution times in seconds. |
| `run_status` | succeeded or failed. |

## Sources

| Source | Table | Freshness (warn / error) | Description |
|---|---|---|---|
| adventureworks | `Sales.Customer` | 48h / 7d | Customers (individuals and stores). |
| adventureworks | `Sales.SalesOrderDetail` | 24h / 48h | One row per product line item of a sales order. |
| adventureworks | `Sales.SalesOrderHeader` | 24h / 48h | One row per sales order (header-level amounts, dates, customer, territory). |
| adventureworks | `Sales.SalesTerritory` | 30d / 90d | Sales territories (regions) the company sells into. |
| adventureworks_person | `Person.Person` | 48h / 7d | People (customers, employees, vendor contacts). |
| adventureworks_production | `Production.Product` | 30d / 90d | Products sold or used to build sold products. |
| adventureworks_production | `Production.ProductCategory` | 30d / 90d | High-level product categories (Bikes, Components, Clothing, Accessories). |
| adventureworks_production | `Production.ProductSubcategory` | 30d / 90d | Product subcategories (e.g. Mountain Bikes). |
| pipeline_audit | `audit.dbt_run_results` | - / - | One row per model, test, seed or snapshot executed by dbt. |
| pipeline_audit | `audit.deployment_history` | - / - | One row per deployment event (started, success, failed, rolled_back). |

## Exposures

| Exposure | Type | Owner | Depends on |
|---|---|---|---|
| sales_performance_dashboard | dashboard | Data Engineering Team | gld_sale_summary_mart, gld_sales_summary, gld_territory_sales |
| customer_segmentation_analysis | analysis | Data Engineering Team | gld_customer_analytics, gld_customer_metrics |
| product_profitability_report | analysis | Data Engineering Team | gld_product_performance, gld_product_analytics |
| pipeline_monitoring_dashboard | dashboard | DataOps Team | mon_pipeline_runs, mon_pipeline_daily_health, mon_deployment_history |
