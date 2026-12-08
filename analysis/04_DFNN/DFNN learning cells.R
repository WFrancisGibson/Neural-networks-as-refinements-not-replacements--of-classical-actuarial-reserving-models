source(here::here("analysis", "00_setup.R"))
fig_dir <- Sys.getenv("CH4_FIG_DIR",
                      here::here(cfg$run_root, cfg$paths$figures, "thesis",
                                 "chapter-4"))
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

n_ay <- cfg$data$n_dev

learn_rows <- readRDS(file.path(paths$interim,
                                paste0(cfg$dfnn$coding$tag,
                                       "_inputs.rds")))$learn_rows
n_learn <- lengths(learn_rows)
data.frame(j = seq_along(n_learn), learning_cells = n_learn)

roles <- c("input C(j-1)", "target C(j)", "observed, not used",
           "latest diagonal")
d <- NULL
for (j in 1:(n_ay - 1)) {
  g <- expand.grid(i = 1:n_ay, dev = 0:(n_ay - 1), j = j)
  g <- g[g$i + g$dev <= n_ay, ]
  g$role <- "observed, not used"
  g$role[g$i + g$dev == n_ay] <- "latest diagonal"
  g$role[g$i <= n_ay - j & g$dev == j - 1] <- "input C(j-1)"
  g$role[g$i <= n_ay - j & g$dev == j] <- "target C(j)"
  d <- rbind(d, g)
}
d$role <- factor(d$role, levels = roles)

hard_space <- function(n) format(n, big.mark = " ", trim = TRUE)
net_lab <- sprintf("Network j = %d\nC(%d) to C(%d)\n%s cells",
                   1:(n_ay - 1), 0:(n_ay - 2), 1:(n_ay - 1),
                   hard_space(n_learn))
d$net <- factor(net_lab[d$j], levels = net_lab)
fill_role <- c("input C(j-1)" = "grey10",
               "target C(j)" = "grey55",
               "observed, not used" = "grey88",
               "latest diagonal" = "white")
ticks <- c(0, 5, 10, 15, n_ay - 1)
p <- ggplot(d, aes(x = dev, y = i - 1, fill = role)) +
  geom_tile(colour = "black", linewidth = 0.1) +
  facet_wrap(~net, ncol = 4) +
  scale_fill_manual(values = fill_role, name = NULL) +
  scale_x_continuous(breaks = ticks, limits = c(-0.5, n_ay - 0.5),
                     expand = c(0, 0)) +
  scale_y_reverse(breaks = ticks, limits = c(n_ay - 0.5, -0.5),
                  expand = c(0, 0)) +
  coord_fixed() +
  labs(x = "Development year", y = "Accident year") +
  theme_bw(base_size = 10, base_family = "Cambria") +
  theme(panel.grid = element_blank(),
        strip.text = element_text(hjust = 0, size = 7),
        panel.spacing = unit(0.15, "cm"),
        axis.text = element_text(size = 7),
        legend.position = "bottom")
ggsave("Figure 4.1.png",
       p,
       path = fig_dir,
       device = ragg::agg_png,
       width = 16.5, height = 21, units = "cm", dpi = 600)
