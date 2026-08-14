install.packages("here")
install.packages("tidyverse")
install.packages("patchwork")

library(here)
library(tidyverse)
library(moments)
library(patchwork)

here()

air_data <- read_csv(here("data", "Air_Transport_Data.csv"))
str(air_data)
summary(air_data)
head(air_data)

sum(air_data$passenger_demand < 0)
air_data %>% filter(passenger_demand < 0)

# Data quality check: passenger_demand cannot be negative (see data dictionary)
n_negative <- sum(air_data$passenger_demand < 0)
n_negative

# Remove invalid rows (impossible negative passenger demand)
air_data_clean <- air_data %>% filter(passenger_demand >= 0)

# Confirm removal
nrow(air_data)
nrow(air_data_clean)

# Final sanity check across all variables post-cleaning
air_data_clean %>%
  summarise(across(everything(), ~sum(. <= 0)))

# Descriptive statistics table for all 7 variables (using cleaned dataset)
descriptive_stats <- air_data_clean %>%
  summarise(across(
    everything(),
    list(
      mean     = ~mean(.),
      median   = ~median(.),
      sd       = ~sd(.),
      skewness = ~skewness(.),
      min      = ~min(.),
      max      = ~max(.)
    ),
    .names = "{.col}__{.fn}"
  )) %>%
  pivot_longer(
    everything(),
    names_to = c("variable", "statistic"),
    names_sep = "__",
    values_to = "value"
  ) %>%
  pivot_wider(
    names_from = statistic,
    values_from = value
  )

descriptive_stats


# Round it for readability
descriptive_stats <- descriptive_stats %>%
  mutate(across(where(is.numeric), ~round(., 2)))

descriptive_stats

# Saving
write_csv(descriptive_stats, here("outputs", "tables", "descriptive_stats.csv"))


# ========================================
# Histograms and Box-plots in a loop
# ========================================

# List of all variables to plot
vars <- names(air_data_clean)

# Loop through each variable: generate + save histogram and boxplot
for (v in vars) {
  
  # Histogram
  p_hist <- ggplot(air_data_clean, aes(x = .data[[v]])) +
    geom_histogram(bins = 20, fill = "#2C7FB8", color = "white") +
    labs(
      title = paste("Distribution of", v),
      x = v,
      y = "Frequency"
    ) +
    theme_minimal()
  
  ggsave(
    here("outputs", "figures", paste0("hist_", v, ".png")),
    plot = p_hist, width = 7, height = 5, dpi = 300
  )
  
  # Boxplot
  p_box <- ggplot(air_data_clean, aes(y = .data[[v]])) +
    geom_boxplot(fill = "#2C7FB8", color = "black") +
    labs(
      title = paste("Boxplot of", v),
      y = v
    ) +
    theme_minimal()
  
  ggsave(
    here("outputs", "figures", paste0("box_", v, ".png")),
    plot = p_box, width = 5, height = 5, dpi = 300
  )
}

# Confirm everything saved
list.files(here("outputs", "figures"))

# -----------------------------------------------------------------------------
# Single figure containing every histogram
hist_list <- list()

for (v in vars) {
  
  p_hist <- ggplot(air_data_clean, aes(x = .data[[v]])) +
    geom_histogram(bins = 20, fill = "#2C7FB8", color = "white") +
    labs(title = v) +
    theme_minimal()
  
  hist_list[[v]] <- p_hist
}

wrap_plots(hist_list, ncol = 3)

ggsave(
  here("outputs", "figures", "hist_all.png"),
  wrap_plots(hist_list, ncol = 3),
  width = 14,
  height = 10,
  dpi = 300
)

# ---------------------------------------------------------------------
# Single figure containing every boxplot
box_list <- list()

for (v in vars) {
  
  p_box <- ggplot(air_data_clean, aes(y = .data[[v]])) +
    geom_boxplot(fill = "#2C7FB8", color = "black", width = 0.4) +
    labs(title = v, x = NULL, y = NULL) +
    theme_minimal() +
    theme(
      axis.text.x = element_blank(),
      axis.ticks.x = element_blank()
    )
  
  box_list[[v]] <- p_box
}

wrap_plots(box_list, ncol = 3)

ggsave(
  here("outputs", "figures", "box_all.png"),
  wrap_plots(box_list, ncol = 3),
  width = 14,
  height = 10,
  dpi = 300
)



# ========================================================

# Systematic IQR-based outlier detection for all 7 variables
outlier_summary <- air_data_clean %>%
  summarise(across(everything(), list(
    Q1 = ~quantile(., 0.25),
    Q3 = ~quantile(., 0.75)
  ), .names = "{.col}__{.fn}")) %>%
  pivot_longer(everything(), names_to = c("variable", "stat"), names_sep = "__", values_to = "value") %>%
  pivot_wider(names_from = stat, values_from = value) %>%
  mutate(
    IQR = Q3 - Q1,
    lower_bound = Q1 - 1.5 * IQR,
    upper_bound = Q3 + 1.5 * IQR
  )

# Count outliers per variable using these bounds
outlier_counts <- sapply(names(air_data_clean), function(v) {
  bounds <- outlier_summary %>% filter(variable == v)
  sum(air_data_clean[[v]] < bounds$lower_bound | air_data_clean[[v]] > bounds$upper_bound)
})

outlier_counts



# =======================DAY-02=================================

# Shapiro-Wilk normality test for all 7 variables
shapiro_results <- sapply(names(air_data_clean), function(v) {
  test <- shapiro.test(air_data_clean[[v]])
  c(W = test$statistic, p_value = test$p.value)
})

shapiro_results <- as.data.frame(t(shapiro_results))
shapiro_results

# ------------------------------------------------------------------
# Q-Q plots for all 7 variables
for (v in names(air_data_clean)) {
  png(here("outputs", "figures", paste0("qq_", v, ".png")), width = 600, height = 500)
  qqnorm(air_data_clean[[v]], main = paste("Q-Q Plot:", v))
  qqline(air_data_clean[[v]], col = "red", lwd = 2)
  dev.off()
}

list.files(here("outputs", "figures"), pattern = "^qq_")

# ----------------------------------------------------------------
# Side-by-side Q-Q plots for the most and least normally distributed variables

png(
  here("outputs", "figures", "qq_comparison.png"),
  width = 1200, height = 500
)

par(mfrow = c(1, 2))

# Passenger Demand
qqnorm(air_data_clean$passenger_demand,
       main = "Passenger Demand")
qqline(air_data_clean$passenger_demand,
       col = "red", lwd = 2)

# Fuel Price
qqnorm(air_data_clean$fuel_price,
       main = "Fuel Price")
qqline(air_data_clean$fuel_price,
       col = "red", lwd = 2)

dev.off()

# Reset plotting layout
par(mfrow = c(1, 1))


# ---------------------------------------------------------------
# Generate combined Q-Q plots for the remaining five variables
png(
  here("outputs", "figures", "qq_remaining_variables.png"),
  width = 1600,
  height = 1400,
  res = 100
)

par(
  mfrow = c(3, 2),       # 3 rows × 2 columns grid
  mar = c(5, 5, 4, 2),   # Increase margins
  cex.main = 1.5,        # Title size
  cex.lab = 1.3,         # Axis label size
  cex.axis = 1.2         # Axis number size
)
 

# List of remaining variables
remaining_vars <- c(
  "airport_traffic",
  "avg_income",
  "avg_ticket_fare",
  "flight_frequency",
  "route_distance"
)

# Generate Q-Q plots
for (v in remaining_vars) {
  
  qqnorm(
    air_data_clean[[v]],
    main = paste("Q-Q Plot:", v)
  )
  
  qqline(
    air_data_clean[[v]],
    col = "red",
    lwd = 2
  )
}

dev.off()

# Reset plotting layout
par(mfrow = c(1, 1))

# =======================DAY-03=================================

# Spearman correlation tests: each independent variable vs. passenger_demand
independent_vars <- c("airport_traffic", "avg_income", "fuel_price",
                      "avg_ticket_fare", "flight_frequency", "route_distance")

spearman_results <- sapply(independent_vars, function(v) {
  test <- cor.test(air_data_clean[[v]], air_data_clean$passenger_demand, method = "spearman")
  c(rho = unname(test$estimate), p_value = test$p.value)
})

spearman_results <- as.data.frame(t(spearman_results))
spearman_results

# Full Spearman correlation matrix (all 7 variables)
cor_matrix <- cor(air_data_clean, method = "spearman")
round(cor_matrix, 3)

#Get the p-values
independent_vars <- c("airport_traffic", "avg_income", "fuel_price",
                      "avg_ticket_fare", "flight_frequency", "route_distance")

spearman_results <- sapply(independent_vars, function(v) {
  test <- cor.test(air_data_clean[[v]], air_data_clean$passenger_demand, method = "spearman")
  c(rho = unname(test$estimate), p_value = test$p.value)
})

spearman_results <- as.data.frame(t(spearman_results))
spearman_results


install.packages("corrplot")
library(corrplot)  # install.packages("corrplot") if not already installed

# Correlation heatmap (full Spearman matrix)
png(here("outputs", "figures", "correlation_heatmap.png"), width = 700, height = 750)
corrplot(cor_matrix,
         method = "color",
         type = "upper",
         addCoef.col = "black",
         tl.col = "black",
         tl.srt = 45,
         col = colorRampPalette(c("#B2182B", "white", "#2166AC"))(200),
         number.cex = 0.8,
         title = "Spearman Correlation Matrix: Air Transport Variables",
         mar = c(0, 0, 2, 0))
dev.off()


# =======================DAY-04=================================

# One scatter plot, understand the anatomy
ggplot(air_data_clean, aes(x = airport_traffic, y = passenger_demand)) +
  geom_point(color = "#2C7FB8", alpha = 0.6) +
  geom_smooth(method = "lm", color = "#D7301F", se = TRUE) +
  labs(
    title = "Passenger Demand vs. Airport Traffic",
    x = "Airport Traffic (Passengers)",
    y = "Passenger Demand (Passengers)"
  ) +
  theme_minimal()

# Loop through all 6 predictors and save
independent_vars <- c("airport_traffic", "avg_income", "fuel_price",
                      "avg_ticket_fare", "flight_frequency", "route_distance")

for (v in independent_vars) {
  p_scatter <- ggplot(air_data_clean, aes(x = .data[[v]], y = passenger_demand)) +
    geom_point(color = "#2C7FB8", alpha = 0.6) +
    geom_smooth(method = "lm", color = "#D7301F", se = TRUE) +
    labs(
      title = paste("Passenger Demand vs.", v),
      x = v,
      y = "Passenger Demand (Passengers)"
    ) +
    theme_minimal()
  
  ggsave(
    here("outputs", "figures", paste0("scatter_", v, ".png")),
    plot = p_scatter, width = 7, height = 5, dpi = 300
  )
}

list.files(here("outputs", "figures"), pattern = "^scatter_")

# ----------------------------------------------------------------------
# Remaining five predictor variables
remaining_vars <- c(
  "avg_income",
  "fuel_price",
  "avg_ticket_fare",
  "flight_frequency",
  "route_distance"
)

# Create an empty list to store plots
scatter_list <- list()

# Generate scatter plots
for (v in remaining_vars) {
  
  p_scatter <- ggplot(air_data_clean, aes(x = .data[[v]], y = passenger_demand)) +
    geom_point(color = "#2C7FB8", alpha = 0.6) +
    geom_smooth(method = "lm", color = "#D7301F", se = TRUE) +
    labs(
      title = paste("Passenger Demand vs.", v),
      x = v,
      y = "Passenger Demand"
    ) +
    theme_minimal()
  
  scatter_list[[v]] <- p_scatter
}

# Combine into a grid
combined_scatter <- wrap_plots(scatter_list, ncol = 2)

# Display grid
combined_scatter

# Save combined figure
ggsave(
  here("outputs", "figures", "scatter_remaining_variables.png"),
  plot = combined_scatter,
  width = 12,
  height = 15,
  dpi = 300
)


# =======================DAY-05=================================

# Fit one model, understand the anatomy
model_airport_traffic <- lm(passenger_demand ~ airport_traffic, data = air_data_clean)
summary(model_airport_traffic)

# Fit six individual SLR models, one per predictor
independent_vars <- c("airport_traffic", "avg_income", "fuel_price",
                      "avg_ticket_fare", "flight_frequency", "route_distance")

slr_models <- lapply(independent_vars, function(v) {
  formula <- as.formula(paste("passenger_demand ~", v))
  lm(formula, data = air_data_clean)
})
names(slr_models) <- independent_vars

# Extract key statistics from each model into one summary table
slr_summary <- lapply(names(slr_models), function(v) {
  m <- slr_models[[v]]
  s <- summary(m)
  data.frame(
    variable        = v,
    intercept       = coef(m)[1],
    slope           = coef(m)[2],
    r_squared       = s$r.squared,
    adj_r_squared   = s$adj.r.squared,
    f_p_value       = pf(s$fstatistic[1], s$fstatistic[2], s$fstatistic[3], lower.tail = FALSE),
    slope_p_value   = s$coefficients[2, 4]
  )
})

# Save the example model (model_airport_traffic) separately
saveRDS(model_airport_traffic, "outputs/models/slr_airport_traffic_model.rds")

# Save all SLR models as a single RDS file
saveRDS(slr_models, "outputs/models/slr_models.rds")

slr_summary <- do.call(rbind, slr_summary)
rownames(slr_summary) <- NULL
slr_summary


# =======================DAY-06=================================

install.packages("car")

# Full Multiple Linear Regression model with all six predictors
mlr_full <- lm(passenger_demand ~ airport_traffic + avg_income + fuel_price +
                 avg_ticket_fare + flight_frequency + route_distance,
               data = air_data_clean)

summary(mlr_full)


#Check multicollinearity (VIF)
library(car)

# Variance Inflation Factor check for multicollinearity
vif(mlr_full)


# Stepwise selection (both directions) based on AIC
mlr_step <- step(mlr_full, direction = "both")
summary(mlr_step)

# Save models
saveRDS(mlr_full, "outputs/models/mlr_full_model.rds")
saveRDS(mlr_step, "outputs/models/mlr_step_model.rds")


# Four diagnostic plots for the final (post-stepwise) model
png(here("outputs", "figures", "mlr_diagnostics.png"), width = 1200, height = 1200)
par(mfrow = c(2, 2))  # arrange 4 plots in a 2x2 grid
plot(mlr_step)
dev.off()


list.files(here("outputs", "figures"), pattern = "mlr_diagnostics")

