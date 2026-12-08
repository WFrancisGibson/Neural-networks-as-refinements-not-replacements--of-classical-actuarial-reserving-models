source(here::here("analysis", "00_setup.R"))
fig_dir <- Sys.getenv("CH9_FIG_DIR",
                      here::here(cfg$run_root, cfg$paths$figures, "thesis",
                                 "chapter-9"))
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

scale <- cfg$data$scale
ro_cfg <- cfg$data$rolling_origin
dat_upper <- readRDS(file.path(paths$interim, "triangles.rds"))$upper / scale
n <- nrow(dat_upper)

parts <- rolling_origin(dat_upper,
                        ro_cfg$test_periods,
                        ro_cfg$vali_periods,
                        ro_cfg$exclude)

roles <- c("Training", "Validation", "Test")
d <- do.call(rbind, lapply(seq_along(parts), function(k) {
  part <- parts[[k]]
  role <- matrix(NA, part$origin, part$origin)
  role[part$train] <- "Training"
  role[part$vali] <- "Validation"
  if (!part$final) role[!is.na(part$test)] <- "Test"
  keep <- !is.na(role)
  data.frame(panel = sprintf("(%s) Valuation year %d", letters[k],
                             part$origin),
             i = row(role)[keep] - 1,
             j = col(role)[keep] - 1,
             role = role[keep])
}))
d$role <- factor(d$role, levels = roles)
table(d$panel, d$role)

ticks <- c(0, 5, 10, 15, n - 1)
p <- ggplot(d, aes(x = j, y = i, fill = role)) +
  geom_tile(colour = "black", linewidth = 0.15) +
  facet_wrap(~panel, nrow = 1) +
  scale_fill_manual(values = c(Training = "grey88",
                               Validation = "grey10",
                               Test = "grey55"),
                    name = NULL) +
  scale_x_continuous(breaks = ticks, limits = c(-0.5, n - 0.5),
                     expand = c(0, 0)) +
  scale_y_reverse(breaks = ticks, limits = c(n - 0.5, -0.5),
                  expand = c(0, 0)) +
  coord_fixed() +
  labs(x = "Development year", y = "Accident year") +
  theme_bw(base_size = 10, base_family = "Cambria") +
  theme(panel.grid = element_blank(),
        strip.background = element_blank(),
        strip.text = element_text(size = 10),
        legend.position = "bottom")
ggsave("Figure 9.1.png",
       p,
       path = fig_dir,
       device = ragg::agg_png,
       width = 16.5, height = 7.5, units = "cm", dpi = 600)
