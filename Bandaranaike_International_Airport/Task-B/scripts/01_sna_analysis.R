# Task B: Social Network Analysis
# CIS6008 - Analytics and Business Intelligence
# Dataset: SriLanka_Aviation_SNA_Dataset.csv


install.packages("igraph") #For network analysis and graph theory
install.packages("ggraph") #For network visualizations
install.packages("tidygraph") # essential helper for ggraph networks

# Load libraries
library(tidyverse)
library(here)
library(igraph)
library(ggraph)
library(tidygraph)
library(patchwork)

# Confirm/create outputs subfolder structure
dir.create("outputs/figures", showWarnings = FALSE)
dir.create("outputs/tables", showWarnings = FALSE)

# Load dataset
sna_data <- read_csv(here("data", "SriLanka_Aviation_SNA_Dataset.csv"))

# Initial inspection
str(sna_data)
summary(sna_data)
head(sna_data)


# Examine unique nodes (all entities appearing as either Source or Target)
all_nodes <- unique(c(sna_data$Source, sna_data$Target))
length(all_nodes)
sort(all_nodes)

# Examine relationship type breakdown
table(sna_data$Relationship)


# Convert to igraph object (directed graph)
sna_graph <- graph_from_data_frame(
  d = sna_data,
  directed = TRUE
)

# Confirm structure
sna_graph
vcount(sna_graph)  # number of nodes (vertices)
ecount(sna_graph)  # number of edges


# Calculate total degree (in + out) for each node, used to scale node size
V(sna_graph)$degree <- degree(sna_graph, mode = "total")
V(sna_graph)$degree


# 1
# Fruchterman-Reingold layout
set.seed(123)  # for reproducibility
p_fr <- ggraph(sna_graph, layout = "fr") +
  geom_edge_link(aes(color = Relationship, width = Weight), alpha = 0.7,
                 arrow = arrow(length = unit(2, "mm")), end_cap = circle(3, "mm")) +
  geom_node_point(aes(size = degree), color = "#2C7FB8") +
  geom_node_text(aes(label = name), repel = TRUE, size = 3) +
  scale_edge_width(range = c(0.3, 2)) +
  labs(title = "Stakeholder Network - Fruchterman-Reingold Layout") +
  theme_void()

p_fr


# 2
# Kamada-Kawai layout
set.seed(123)
p_kk <- ggraph(sna_graph, layout = "kk") +
  geom_edge_link(aes(color = Relationship, width = Weight), alpha = 0.7,
                 arrow = arrow(length = unit(2, "mm")), end_cap = circle(3, "mm")) +
  geom_node_point(aes(size = degree), color = "#2C7FB8") +
  geom_node_text(aes(label = name), repel = TRUE, size = 3) +
  scale_edge_width(range = c(0.3, 2)) +
  labs(title = "Stakeholder Network - Kamada-Kawai Layout") +
  theme_void()

p_kk


#3
# Circle layout
p_circle <- ggraph(sna_graph, layout = "circle") +
  geom_edge_link(aes(color = Relationship, width = Weight), alpha = 0.7,
                 arrow = arrow(length = unit(2, "mm")), end_cap = circle(3, "mm")) +
  geom_node_point(aes(size = degree), color = "#2C7FB8") +
  geom_node_text(aes(label = name), repel = TRUE, size = 3) +
  scale_edge_width(range = c(0.3, 2)) +
  labs(title = "Stakeholder Network - Circle Layout") +
  theme_void()

p_circle


# Finalize and save
set.seed(123)
p_final <- ggraph(sna_graph, layout = "kk") +
  geom_edge_link(aes(color = Relationship, width = Weight), alpha = 0.7,
                 arrow = arrow(length = unit(2, "mm")), end_cap = circle(3, "mm")) +
  geom_node_point(aes(size = degree), color = "#2C7FB8") +
  geom_node_text(aes(label = name), repel = TRUE, size = 3) +
  scale_edge_width(range = c(0.3, 2)) +
  labs(title = "Sri Lanka Aviation Stakeholder Network — Emergency Coordination") +
  theme_void()

ggsave(here("outputs", "figures", "network_map_final.png"),
       plot = p_final, width = 10, height = 7, dpi = 300)

# ----------------------------------------------------------
# 1. Define a clean base plot function to avoid repeating code
build_network_plot <- function(graph, layout_type, plot_title) {
  set.seed(123)
  
  ggraph(graph, layout = layout_type) +
    geom_edge_link(
      aes(color = Relationship, width = Weight), 
      alpha = 0.6,
      arrow = arrow(length = unit(2, "mm")), 
      end_cap = circle(3, "mm")
    ) +
    geom_node_point(aes(size = degree), color = "#2C7FB8") +
    geom_node_text(
      aes(label = name), 
      repel = TRUE, 
      size = 2.8,
      max.overlaps = Inf,      # Prevents missing labels
      point.padding = unit(0.3, "lines"), # Pushes text away from node dots
      box.padding = unit(0.3, "lines")
    ) +
    scale_edge_width(range = c(0.3, 1.5), guide = "legend") +
    scale_size_continuous(range = c(2, 6)) +
    labs(title = plot_title) +
    theme_void() +
    theme(
      plot.title = element_text(size = 11, face = "bold", hjust = 0.5),
      plot.margin = margin(10, 10, 10, 10)
    )
}

# 2. Build the individual plots
p_fr     <- build_network_plot(sna_graph, "fr",     "Fruchterman-Reingold")
p_kk     <- build_network_plot(sna_graph, "kk",     "Kamada-Kawai")
p_circle <- build_network_plot(sna_graph, "circle", "Circle")

# 3. Combine with Patchwork & Collect Legends
combined_plot <- (p_fr + p_kk + p_circle) + 
  plot_layout(guides = "collect") + 
  plot_annotation(
    title = "Comparison of Stakeholder Network Layouts",
    theme = theme(
      plot.title = element_text(size = 15, face = "bold", hjust = 0.5)
    )
  ) & 
  theme(
    legend.position = "bottom",
    legend.box = "horizontal",
    legend.title = element_text(size = 9, face = "bold"),
    legend.text = element_text(size = 8)
  )

# 4. Save with appropriate dimensions
ggsave(
  filename = here("outputs", "figures", "stakeholder_network_comparison.png"),
  plot = combined_plot,
  width = 16,     # Wide width gives network labels room to spread out
  height = 7,
  dpi = 300
)
# ----------------------------------------------------------



# Calculate centrality metrics
degree_cent <- degree(sna_graph, mode = "total")
betweenness_cent <- betweenness(sna_graph, directed = TRUE)
closeness_cent <- closeness(sna_graph, mode = "total")

# Combine into one table
centrality_table <- data.frame(
  Stakeholder = V(sna_graph)$name,
  Degree = degree_cent,
  Betweenness = round(betweenness_cent, 2),
  Closeness = round(closeness_cent, 4)
)

# Sort by Degree Centrality (descending), per checklist requirement
centrality_table <- centrality_table[order(-centrality_table$Degree), ]
rownames(centrality_table) <- NULL
centrality_table


# Verify no NaN/missing values in the centrality calculations
sum(is.na(centrality_table))


write_csv(centrality_table, here("outputs", "tables", "centrality_metrics.csv"))



# Identify top 3 hubs (by degree) and top 3 bridges (by betweenness)
top_hubs <- centrality_table[order(-centrality_table$Degree), ][1:3, ]
top_bridges <- centrality_table[order(-centrality_table$Betweenness), ][1:3, ]

top_hubs
top_bridges


# Community detection using Walktrap algorithm (works on directed or undirected graphs)
set.seed(123)
communities <- cluster_walktrap(sna_graph)

# View community membership
membership(communities)
sizes(communities)
modularity(communities)


# Visualize communities overlaid on the network
set.seed(123)
p_community <- ggraph(sna_graph, layout = "kk") +
  geom_edge_link(alpha = 0.4, arrow = arrow(length = unit(2, "mm")), end_cap = circle(3, "mm")) +
  geom_node_point(aes(size = degree, color = as.factor(membership(communities))), show.legend = c(size = TRUE, color = TRUE)) +
  geom_node_text(aes(label = name), repel = TRUE, size = 3) +
  labs(title = "Stakeholder Network - Community Detection (Walktrap)", color = "Community") +
  theme_void()

p_community

ggsave(here("outputs", "figures", "community_detection.png"),
       plot = p_community, width = 10, height = 7, dpi = 300)



# Baseline network metrics (before node removal)
baseline_diameter <- diameter(sna_graph, directed = TRUE)
baseline_avg_path <- mean_distance(sna_graph, directed = TRUE)
baseline_components <- components(sna_graph, mode = "weak")$no

baseline_diameter
baseline_avg_path
baseline_components


# Simulate removal of Air Traffic Control (ATC)
graph_no_atc <- delete_vertices(sna_graph, "Air Traffic Control (ATC)")

diameter_no_atc <- diameter(graph_no_atc, directed = TRUE)
avg_path_no_atc <- mean_distance(graph_no_atc, directed = TRUE)
components_no_atc <- components(graph_no_atc, mode = "weak")$no

diameter_no_atc
avg_path_no_atc
components_no_atc


# Simulate removal of Customs & Immigration
graph_no_customs <- delete_vertices(sna_graph, "Customs & Immigration")

diameter_no_customs <- diameter(graph_no_customs, directed = TRUE)
avg_path_no_customs <- mean_distance(graph_no_customs, directed = TRUE)
components_no_customs <- components(graph_no_customs, mode = "weak")$no

diameter_no_customs
avg_path_no_customs
components_no_customs


# Comparison table: baseline vs. each simulated failure
vulnerability_comparison <- data.frame(
  Scenario = c("Baseline (Intact Network)", "ATC Removed", "Customs & Immigration Removed"),
  Diameter = c(baseline_diameter, diameter_no_atc, diameter_no_customs),
  Avg_Path_Length = round(c(baseline_avg_path, avg_path_no_atc, avg_path_no_customs), 3),
  Num_Components = c(baseline_components, components_no_atc, components_no_customs)
)

vulnerability_comparison

write_csv(vulnerability_comparison, here("outputs", "tables", "vulnerability_analysis.csv"))


# Combined failure: both ATC and Customs & Immigration removed simultaneously
graph_combined_failure <- delete_vertices(sna_graph, c("Air Traffic Control (ATC)", "Customs & Immigration"))

diameter_combined <- diameter(graph_combined_failure, directed = TRUE)
avg_path_combined <- mean_distance(graph_combined_failure, directed = TRUE)
components_combined <- components(graph_combined_failure, mode = "weak")$no

diameter_combined
avg_path_combined
components_combined

# Check if any node became completely isolated (in-degree AND out-degree = 0)
isolates_combined <- V(graph_combined_failure)[degree(graph_combined_failure, mode = "total") == 0]
isolates_combined

