suppressPackageStartupMessages({
  library(data.table)
  library(ggplot2)
})

config_file <- here::here("config.yml")
cfg <- config::get(config = "default", file = config_file)
datasets <- c(baseline = "Baseline",
              superimposed_inflation = "Superimposed inflation",
              longer_reporting_delay = "Longer reporting delay")
data_dir <- function(path, dataset) {
  here::here(cfg$run_root, cfg$paths[[path]], dataset)
}
fig_dir <- Sys.getenv("CH11_FIG_DIR",
                      here::here(cfg$run_root, cfg$paths$figures, "thesis",
                                 "chapter-11"))

variants <- c(claim_level_split_refit = "claim-level split, refit",
              rolling_origin_refit = "rolling origin, refit",
              rolling_origin_partition = "rolling origin, partition network")
variant_lab <- paste("bCCNN:", variants)
variant_title <- paste0(toupper(substr(variants, 1, 1)), substring(variants, 2))

grid_cfg <- cfg$bccnn$grid
designs <- sapply(grid_cfg$hidden, paste, collapse = "-")
design_lab <- paste0("Hidden layers (",
                     sapply(grid_cfg$hidden, paste, collapse = ", "), ")")
optimisers <- unlist(grid_cfg$optimizers)
opt_lab <- c(sgd = "SGD", sgd_momentum = "SGD momentum",
             sgd_nesterov = "SGD Nesterov", adagrad = "Adagrad",
             adadelta = "Adadelta", rmsprop = "RMSprop", adam = "Adam",
             adamw = "AdamW", adamax = "Adamax", nadam = "Nadam")
rules <- c(fixed = "Fixed rule", moving_average = "Moving average rule",
           patience = "Patience rule")
settings <- c("hidden", "activation", "dropout", "optimizer", "batch_size")
established <- list(hidden = paste(cfg$bccnn$model$hidden, collapse = "-"),
                    hidden_lab = paste(cfg$bccnn$model$hidden,
                                       collapse = ", "),
                    activation = cfg$bccnn$model$activation,
                    dropout = cfg$bccnn$model$dropout,
                    batch_size = "full")
stopifnot(length(designs) <= 4, length(optimisers) <= 3,
          optimisers %in% names(opt_lab),
          names(rules) %in% unlist(cfg$bccnn$stopping$rules),
          established$hidden %in% designs)

exploded <- 3

blue <- "#4472C4"
orange <- "#ED7D31"
green <- "#70AD47"
gold <- "#FFC000"
grid_grey <- "#D9D9D9"
area_grey <- "#D0D0D0"
mark_grey <- "#7F7F7F"
series_colour <- c(blue, orange, green, gold)
series_shape <- c(21, 24, 22, 23)
series_size <- c(1.60, 1.38, 1.75, 1.50)
series_line <- c("solid", "52", "11", "solid")
dashed <- "43"
diverging <- c("#1F3864", blue, "#FFFFFF", orange, "#843C0C")

families <- unique(systemfonts::system_fonts()$family)
font_family <- c("Cambria", "Caladea", "serif")
font_family <- font_family[font_family %in% c(families, "serif")][1]
if (font_family != "Cambria") {
  message("Cambria is not installed: the figures use ", font_family)
}
font_pt <- 10
font_small <- 9
line_height <- 0.90
minus <- "\u2212"
thin <- "\u2009"
tau <- "\u03c4"
phi_hat <- function(estimate) {
  sprintf('hat(italic("\u03c6"))[%s]', estimate)
}
ccodp_label <- function(estimate) {
  sprintf('"ccODP (" * %s * ")"', phi_hat(estimate))
}

fig_w <- 16.5
dpi <- 600
left_cm <- 2.65
ylab_cm <- 0.86
right_cm <- 0.20
top_cm <- 0.25
bottom_cm <- 0.10
title_cm <- 0.50
x_num_cm <- 0.66
x_label_cm <- 0.45
gap_cm <- 0.28
note_cm <- 0.42
legend_gap_cm <- 0.18
legend_row_cm <- 0.50
legend_rows <- 3
panel_w <- fig_w - left_cm - right_cm

cm <- function(x) unit(x, "cm")
lwd_pt <- function(w) w * 96 / 72 / .pt

num <- function(v, digits = 0) {
  s <- formatC(abs(v), format = "f", digits = digits, big.mark = thin)
  paste0(ifelse(round(v, digits) < 0, minus, ""), s)
}
pct <- function(v, digits = 0) paste0(num(v, digits), "%")
pct_auto <- function(v) {
  digits <- sapply(v, function(x) {
    which(abs(round(x, 0:2) - x) < 1e-9)[1] - 1
  })
  digits[is.na(digits)] <- 2
  mapply(pct, v, digits)
}
tint <- function(colour, share) {
  rgb(t(255 - share * (255 - col2rgb(colour))), maxColorValue = 255)
}

round_ticks <- function(limits, n) {
  for (step in sort(as.vector(outer(c(1, 2, 2.5, 5), 10^(-4:6))))) {
    k <- ceiling(limits[1] / step - 1e-9):floor(limits[2] / step + 1e-9)
    if (length(k) <= n) break
  }
  round(step * k, 10)
}
tick_digits <- function(ticks) {
  if (length(ticks) < 2) return(0)
  step <- min(diff(ticks))
  which(abs(round(step, 0:6) - step) < 1e-9 * max(1, abs(step)))[1] - 1
}
padded <- function(values, share = 0.05) {
  lo <- min(values)
  hi <- max(values)
  span <- if (hi - lo > 1e-9 * max(abs(c(lo, hi)))) hi - lo else abs(hi)
  c(lo - share * span, hi + share * span)
}

theme_ch11 <- function(text_pt = font_pt) {
  list(coord_cartesian(clip = "off"), theme_ch11_elements(text_pt))
}
theme_ch11_elements <- function(text_pt = font_pt) {
  theme_bw(base_size = font_pt, base_family = font_family) +
    theme(text = element_text(colour = "black"),
          axis.text = element_text(size = text_pt, colour = "black"),
          axis.text.y = element_text(margin = margin(r = 3)),
          axis.title = element_blank(),
          axis.ticks = element_line(colour = "black", linewidth = lwd_pt(0.6)),
          axis.ticks.length = unit(3, "pt"),
          panel.border = element_rect(colour = "black", fill = NA,
                                      linewidth = lwd_pt(0.6)),
          panel.grid.major.x = element_blank(),
          panel.grid.major.y = element_line(colour = grid_grey,
                                            linewidth = lwd_pt(0.5)),
          panel.grid.minor = element_blank(),
          legend.position = "bottom",
          legend.title = element_blank(),
          legend.text = element_text(size = font_pt,
                                     margin = margin(l = 6, r = 0)),
          legend.key = element_blank(),
          legend.key.width = unit(20, "pt"),
          legend.key.height = unit(legend_row_cm, "cm"),
          legend.key.spacing.x = unit(24, "pt"),
          legend.key.spacing.y = unit(0, "pt"),
          legend.margin = margin(),
          legend.box.margin = margin(),
          legend.box.spacing = unit(0, "pt"),
          legend.background = element_blank(),
          plot.title = element_text(size = font_pt, hjust = 0.5, vjust = 0,
                                    margin = margin(b = 0.10, unit = "cm")),
          plot.title.position = "panel",
          plot.margin = margin(),
          plot.background = element_blank())
}
x_text_45 <- function() {
  theme(axis.text.x = element_text(angle = 45, hjust = 1, vjust = 1,
                                   margin = margin(t = 2)))
}

legend_key <- function(label, shape = NA, fill = NA, colour = "black",
                       size = 1.5, stroke = 0.5, linetype = "blank",
                       linewidth = 0.5, math = FALSE) {
  data.frame(label, shape, fill, colour, size, stroke, linetype, linewidth,
             math)
}
key_marker <- function(k, label) {
  legend_key(label, shape = series_shape[k], fill = series_colour[k],
             colour = "white", size = series_size[k] + 0.5, stroke = 0.1)
}
key_series <- function(k, label, linetype = series_line[k], marker = FALSE,
                       math = FALSE) {
  legend_key(label, shape = if (marker) series_shape[k] else NA,
             fill = series_colour[k], colour = series_colour[k],
             size = series_size[k] + 0.3, stroke = 0.1, linetype = linetype,
             linewidth = lwd_pt(1.3), math = math)
}
key_diamond <- function(label, line = FALSE) {
  legend_key(label, shape = 23, fill = "white", size = 2.45, stroke = 0.6,
             linetype = if (line) "solid" else "blank",
             linewidth = lwd_pt(0.9))
}
key_line <- function(label, linetype = "solid", colour = "black",
                     linewidth = lwd_pt(0.9), math = FALSE) {
  legend_key(label, colour = colour, linetype = linetype,
             linewidth = linewidth, math = math)
}
key_area <- function(label, colour = area_grey, math = FALSE) {
  key_line(label, colour = colour, linewidth = 2.6, math = math)
}
key_empty <- function(n) legend_key(strrep(" ", n))
legend_layers <- function(keys, rows) {
  labels <- keys$label
  if (any(keys$math)) {
    labels <- do.call(expression, lapply(seq_along(labels), function(k) {
      if (keys$math[k]) str2lang(labels[k]) else labels[k]
    }))
  }
  keys$label <- factor(keys$label, levels = keys$label)
  none <- data.frame(label = keys$label, x = NA_real_, y = NA_real_)
  list(geom_point(data = none, aes(x = x, y = y, colour = label),
                  na.rm = TRUE),
       geom_line(data = none, aes(x = x, y = y, colour = label),
                 na.rm = TRUE),
       scale_colour_manual(
         values = setNames(keys$colour, keys$label), labels = labels,
         drop = FALSE,
         guide = guide_legend(nrow = rows, byrow = FALSE,
                              override.aes = list(shape = keys$shape,
                                                  fill = keys$fill,
                                                  size = keys$size,
                                                  stroke = keys$stroke,
                                                  linetype = keys$linetype,
                                                  linewidth = keys$linewidth,
                                                  alpha = 1))
       ))
}
legend_table <- function(keys, rows) {
  g <- ggplotGrob(ggplot() + legend_layers(keys, rows) + theme_ch11())
  box <- g$grobs[[which(g$layout$name == "guide-box-bottom")]]
  list(grob = box,
       w = sum(grid::convertWidth(box$widths, "cm", valueOnly = TRUE)),
       h = sum(grid::convertHeight(box$heights, "cm", valueOnly = TRUE)))
}

place <- function(grob, x, y, w, h) {
  grid::gTree(children = grid::gList(grob),
              vp = grid::viewport(x = cm(x), y = unit(1, "npc") - cm(y),
                                  width = cm(w), height = cm(h),
                                  just = c("left", "top")))
}
text_at <- function(label, x, y, turned = FALSE, size = font_pt) {
  grid::textGrob(label, x = cm(x), y = unit(1, "npc") - cm(y),
                 hjust = 0.5, vjust = if (turned) 0 else 1,
                 rot = if (turned) 90 else 0,
                 gp = grid::gpar(fontsize = size, fontfamily = font_family,
                                 lineheight = line_height))
}
text_width <- function(label, size = font_pt) {
  grid::convertWidth(grid::grobWidth(text_at(label, 0, 0, size = size)),
                     "cm", valueOnly = TRUE)
}
wrap_text <- function(sentence, width) {
  words <- strsplit(sentence, " ", fixed = TRUE)[[1]]
  lines <- words[1]
  for (word in words[-1]) {
    longer <- paste(lines[length(lines)], word)
    if (text_width(longer) <= width) {
      lines[length(lines)] <- longer
    } else {
      lines <- c(lines, word)
    }
  }
  lines
}

panel_table <- function(p, w, h, axis_l, axis_b, title) {
  g <- ggplotGrob(p)
  col <- function(name) unique(g$layout$l[g$layout$name == name])
  row <- function(name) unique(g$layout$t[g$layout$name == name])
  stopifnot(length(col("panel")) == 1, length(row("title")) == 1)
  g$widths <- cm(rep(0, length(g$widths)))
  g$widths[col("axis-l")] <- cm(axis_l)
  g$widths[col("panel")] <- cm(w)
  g$heights <- cm(rep(0, length(g$heights)))
  g$heights[row("title")] <- cm(title)
  g$heights[row("panel")] <- cm(h)
  g$heights[row("axis-b")] <- cm(axis_b)
  g
}
panel <- function(plot, x = left_cm, w = panel_w, axis_l = left_cm - ylab_cm) {
  list(plot = plot, x = x, w = w, axis_l = axis_l)
}
row_title <- function(label) {
  list(height = x_label_cm,
       draw = function(y, centre) list(text_at(label, centre, y)))
}
row_labels <- function(labels, x, height = x_label_cm) {
  list(height = height,
       draw = function(y, centre) {
         lapply(seq_along(labels), function(k) text_at(labels[k], x[k], y))
       })
}
row_gap <- function(height) {
  list(height = height, draw = function(y, centre) list())
}

compose <- function(panels, panel_h, axis_b, title = 0, y_title = NULL,
                    y_title_x = ylab_cm, rows = list(), notes = NULL,
                    keys = NULL, key_rows = legend_rows) {
  parts <- list()
  y <- top_cm
  for (p in panels) {
    table <- panel_table(p$plot, p$w, panel_h, p$axis_l, axis_b, title)
    parts <- c(parts, list(place(table, p$x - p$axis_l, y, p$axis_l + p$w,
                                 title + panel_h + axis_b)))
  }
  last <- panels[[length(panels)]]
  centre <- (panels[[1]]$x + last$x + last$w) / 2
  fits <- function(width) {
    centre - width / 2 >= 0.03 && centre + width / 2 <= fig_w - 0.03
  }
  if (!is.null(y_title)) {
    parts <- c(parts, list(text_at(y_title, y_title_x,
                                   y + title + panel_h / 2, turned = TRUE)))
  }
  y <- y + title + panel_h + axis_b
  for (r in rows) {
    parts <- c(parts, r$draw(y, centre))
    y <- y + r$height
  }
  if (length(notes) > 0) {
    y <- y + gap_cm
    stopifnot("a line of the note is too wide" =
                all(sapply(notes, function(line) fits(text_width(line)))))
    for (line in notes) {
      parts <- c(parts, list(text_at(line, centre, y)))
      y <- y + note_cm
    }
  }
  if (!is.null(keys)) {
    y <- y + if (length(notes) > 0) legend_gap_cm else gap_cm
    legend <- legend_table(keys, key_rows)
    stopifnot("the legend is too wide" = fits(legend$w))
    parts <- c(parts, list(place(legend$grob, centre - legend$w / 2, y,
                                 legend$w, legend$h)))
    y <- y + legend$h
  }
  g <- grid::gTree(children = do.call(grid::gList, parts))
  attr(g, "h_cm") <- y + bottom_cm
  g
}
note_lines <- function(sentences, width = panel_w) {
  unlist(lapply(sentences, function(sentence) {
    lines <- wrap_text(sentence, width)
    for (narrower in seq(width, 0.5 * width, by = -0.25)) {
      again <- wrap_text(sentence, narrower)
      if (length(again) > length(lines)) break
      lines <- again
    }
    lines
  }))
}
fitted_ticks <- function(limits, w, label, size = font_pt, gap = 0.25,
                         beyond = 0.15) {
  at <- function(v) (v - limits[1]) / diff(limits) * w
  for (step in sort(as.vector(outer(c(1, 2, 2.5, 5), 10^(-4:6))))) {
    for (shift in c(0, 0.5)) {
      k <- ceiling(limits[1] / step - shift - 1e-9):
        floor(limits[2] / step - shift + 1e-9)
      if (length(k) < 2 || length(k) > 14) next
      ticks <- round(step * (k + shift), 10)
      half <- sapply(label(ticks), text_width, size = size) / 2
      inside <- at(ticks) - half >= -beyond & at(ticks) + half <= w + beyond
      ticks <- ticks[inside]
      half <- half[inside]
      n <- length(ticks)
      if (n >= 2 && all(diff(at(ticks)) >= half[-n] + half[-1] + gap)) {
        return(ticks)
      }
    }
  }
  stop("no tick marks fit the axis")
}

save_figure <- function(make, number) {
  device <- function(file, h_cm) {
    ragg::agg_png(file, width = round(fig_w / 2.54 * dpi),
                  height = floor(h_cm / 2.54 * dpi), units = "px",
                  res = dpi, background = "white")
  }
  scratch <- tempfile(fileext = ".png")
  device(scratch, 10)
  g <- make()
  invisible(dev.off())
  unlink(scratch)
  file <- file.path(fig_dir, paste0("Figure ", number, ".png"))
  device(file, attr(g, "h_cm"))
  grid::grid.draw(g)
  invisible(dev.off())
  file
}

scale_linear <- function() list(name = "linear", fwd = identity, inv = identity)
scale_sym_log <- function(lin, decades = 1.7) {
  list(name = "pseudo-log",
       fwd = function(y) {
         ifelse(abs(y) <= lin, y / lin * decades,
                sign(y) * (decades + log10(pmax(abs(y), lin) / lin)))
       },
       inv = function(t) {
         ifelse(abs(t) <= decades, t / decades * lin,
                sign(t) * lin * 10^(abs(t) - decades))
       })
}

ticks_log <- function(lo, hi, start, mantissas) {
  v <- as.vector(outer(mantissas, 10^(floor(log10(start)):7)))
  v <- sort(unique(c(v[v >= start * 0.999], start)))
  sort(c(0, v[v <= hi], -v[-v >= lo]))
}
ticks_prune <- function(ticks, scale, cm_per_unit, min_gap_cm = 0.30) {
  keep <- 0
  for (s in c(1, -1)) {
    last <- 0
    for (t in sort(abs(ticks[ticks * s > 0])) * s) {
      if (abs(scale$fwd(t) - scale$fwd(last)) * cm_per_unit >= min_gap_cm) {
        keep <- c(keep, t)
        last <- t
      }
    }
  }
  sort(keep)
}
ticks_choose <- function(lo, hi, start, scale, cm_per_unit) {
  for (mantissas in list(c(1, 2, 5), 1)) {
    all_ticks <- ticks_log(lo, hi, start, mantissas)
    kept <- ticks_prune(all_ticks, scale, cm_per_unit)
    if (all(setdiff(all_ticks, kept) %in% c(start, -start))) break
  }
  kept
}

bias_axis <- function(scale, values, panel_h, step = NULL, start = NULL,
                      ticks = NULL, pad = 0.04) {
  lo <- min(values)
  hi <- max(values)
  title <- "Reserve bias (% of the true reserve"
  if (scale$name == "linear") {
    span <- hi - lo
    limits <- c(lo - 1.5 * pad * span, hi + 1.5 * pad * span)
    ticks <- seq(step * floor(limits[1] / step), limits[2], by = step)
    ticks <- ticks[ticks >= limits[1]]
    title <- paste0(title, ")")
  } else {
    span <- scale$fwd(hi) - scale$fwd(lo)
    limits <- scale$inv(c(scale$fwd(lo) - pad * span,
                          scale$fwd(hi) + pad * span))
    cm_per_unit <- panel_h / (span * (1 + 2 * pad))
    if (is.null(ticks)) {
      ticks <- ticks_choose(limits[1], limits[2], start, scale, cm_per_unit)
    } else {
      ticks <- ticks_prune(ticks[ticks >= limits[1] & ticks <= limits[2]],
                           scale, cm_per_unit)
    }
    title <- paste0(title, ",\npseudo-logarithmic scale)")
  }
  list(title = title,
       scale = scale_y_continuous(
         transform = scales::new_transform(scale$name, scale$fwd, scale$inv),
         limits = limits, breaks = ticks, labels = pct_auto(ticks),
         expand = c(0, 0)
       ))
}

bccnn_table <- function(dataset, name, ...) {
  fread(file.path(data_dir("tables", dataset), "03_bCCNN",
                  paste0("bccnn_", name, ".csv")), ...)
}
ccodp_table <- function(dataset, name) {
  fread(file.path(data_dir("tables", dataset), "02_ccODP",
                  paste0("ccodp_", name, ".csv")))
}
quantity <- function(d, name) {
  value <- d$value[d$quantity == name]
  stopifnot(length(value) == 1)
  value
}

ccodp_of <- function(dataset) {
  results <- bccnn_table(dataset, paste0(names(variants)[1], "_results"))
  partitions <- bccnn_table(dataset, "rolling_origin_refit_rolling_origin")
  pooled <- partitions$test_loss_per_cell_ccODP[is.na(partitions$origin)]
  stopifnot(length(pooled) == 1)
  list(true = quantity(results, "true reserves"),
       reserve = quantity(results, "CL reserves (ccODP)"),
       bias = quantity(results, "bias CL (%)"),
       test_loss = pooled)
}

history_of <- function(dataset, variant) {
  h <- bccnn_table(dataset, paste0(variant, "_history_validation"))
  best <- quantity(bccnn_table(dataset, paste0(variant, "_validation")),
                   "step with lowest validation loss")
  stopifnot(h$epoch == seq_len(nrow(h)) - 1,
            best == h$epoch[which.min(h$vali)])
  for (v in intersect(c("train", "vali", "truth"), names(h))) {
    h[[paste0(v, "_rel")]] <- 100 * (h[[v]] / h[[v]][1] - 1)
  }
  list(epochs = h, best = best)
}

kernel_density <- function(draws, grid) {
  bandwidth <- sd(draws) * (4 / (3 * length(draws)))^0.2
  sapply(grid, function(g) mean(dnorm(g, mean = draws, sd = bandwidth)))
}

grid_runs <- function(dataset) {
  d <- bccnn_table(dataset, "grid_runs",
                   colClasses = list(character = c("hidden", "batch_size")))
  d <- d[d$rule %in% names(rules)]
  stopifnot(d$hidden %in% designs, d$optimizer %in% optimisers,
            nrow(d) == nrow(unique(d[, c(settings, "rule"), with = FALSE])) *
              grid_cfg$seeds)
  d$failed <- !is.finite(d$reserve) | !is.finite(d$loss_out)
  d
}
grid_means <- function(dataset) {
  runs <- grid_runs(dataset)
  means <- runs[, list(seeds = .N, failed = sum(failed),
                       bias = mean(bias_pct[!failed]),
                       test_loss = mean(test_loss_per_cell, na.rm = TRUE)),
                by = c(settings, "rule")]
  means$hidden <- factor(means$hidden, levels = designs)
  means$optimizer <- factor(means$optimizer, levels = optimisers)
  means$rule <- factor(means$rule, levels = names(rules))
  means[order(means$rule, means$optimizer, means$hidden, means$activation,
              means$dropout, means$batch_size)]
}
grid_nagging <- function(dataset) {
  d <- bccnn_table(dataset, "grid_nagging",
                   colClasses = list(character = c("hidden", "batch_size")))
  d <- d[d$networks == grid_cfg$seeds & d$rule %in% names(rules) &
           d$hidden == established$hidden &
           d$activation == established$activation &
           d$dropout == established$dropout &
           d$batch_size == established$batch_size]
  stopifnot(nrow(d) == length(rules) * length(optimisers))
  d$bias <- ifelse(is.finite(d$reserve) & is.finite(d$loss_out), d$bias_pct,
                   NA)
  d$optimizer <- factor(d$optimizer, levels = optimisers)
  d$rule <- factor(d$rule, levels = names(rules))
  d
}

failed_note <- function(means) {
  cells <- means[, list(runs = sum(seeds), failed = sum(failed)),
                 by = c("rule", "optimizer")]
  cells <- cells[cells$failed > 0]
  if (nrow(cells) == 0) return("No run failed (diverged or zero reserve).")
  where <- paste0(opt_lab[as.character(cells$optimizer)], " under the ",
                  tolower(rules[as.character(cells$rule)]))
  whole <- cells$failed == cells$runs
  c(if (any(whole)) {
    paste0("Not shown: ", paste(where[whole], collapse = " and "),
           ", where all ", paste(cells$runs[whole], collapse = " and "),
           " runs failed (diverged or zero reserve).")
  },
  if (any(!whole)) {
    paste0("Failed runs (diverged or zero reserve) left out of the mean bias: ",
           paste0(cells$failed[!whole], " of ", where[!whole],
                  collapse = ", "), ".")
  })
}

strip_offsets <- function(n, width) {
  if (n <= 1) return(rep(0, n))
  coprime <- function(a, b) {
    while (b > 0) {
      r <- a %% b
      a <- b
      b <- r
    }
    a == 1
  }
  step <- seq_len(n)[seq_len(n) > 0.37 * n & sapply(seq_len(n), coprime, n)][1]
  seq(-width, width, length.out = n)[(seq_len(n) * step) %% n + 1]
}

series_points <- function(d, smaller = 0) {
  d <- data.frame(x = d$x, y = d$y, shape = series_shape[d$series],
                  fill = series_colour[d$series],
                  size = series_size[d$series] - smaller)
  list(geom_point(data = d, aes(x = x, y = y, shape = shape, fill = fill,
                                size = size),
                  colour = "white", stroke = 0.1, alpha = 0.92),
       scale_shape_identity(), scale_fill_identity(), scale_size_identity())
}
diamond_points <- function(d) {
  geom_point(data = d, aes(x = x, y = y), shape = 23, fill = "white",
             colour = "black", size = 2.3, stroke = 0.6)
}
reference_line <- function(at, across, ...) {
  if (across) {
    geom_hline(yintercept = at, ...)
  } else {
    geom_vline(xintercept = at, ...)
  }
}
true_line <- function(at, across = TRUE) {
  reference_line(at, across, colour = "black", linewidth = lwd_pt(0.9))
}
ccodp_line <- function(at, across = TRUE) {
  reference_line(at, across, colour = "black", linewidth = lwd_pt(0.9),
                 linetype = dashed)
}
epoch_axis <- function(last) {
  scale_x_continuous(limits = c(-0.03, 1.03) * last,
                     breaks = seq(0, last, length.out = 5), labels = num,
                     expand = c(0, 0))
}
epoch_title <- "Epoch (full-batch gradient descent step)"

density_plot <- function(area, curves, ccodp, w, title = NULL) {
  draws <- c(area, unlist(curves))
  grid <- seq(min(draws), max(draws), length.out = 512)
  limits <- padded(grid, 0.03)
  shaded <- data.frame(x = grid, y = kernel_density(area, grid))
  top <- max(shaded$y)
  p <- ggplot() +
    geom_area(data = shaded, aes(x = x, y = y), fill = area_grey) +
    true_line(ccodp$true, across = FALSE) +
    ccodp_line(ccodp$reserve, across = FALSE)
  for (k in seq_along(curves)) {
    curve <- data.frame(x = grid, y = kernel_density(curves[[k]], grid))
    top <- max(top, curve$y)
    p <- p + geom_line(data = curve, aes(x = x, y = y),
                       colour = series_colour[k], linetype = series_line[k],
                       linewidth = lwd_pt(1.3))
  }
  p + scale_x_continuous(limits = limits,
                         breaks = fitted_ticks(limits, w, num, gap = 0.35),
                         labels = num, expand = c(0, 0)) +
    scale_y_continuous(limits = c(0, 1.06 * top), breaks = NULL,
                       expand = c(0, 0)) +
    labs(title = title) + theme_ch11()
}
density_title <- "Bootstrap total reserve (millions)"
density_left <- 0.80
density_right <- 0.35

ccodp_bootstrap_figure <- function(panel_h = 4.4, between = 0.35) {
  n <- length(datasets)
  w <- (fig_w - density_left - density_right - (n - 1) * between) / n
  panels <- lapply(seq_len(n), function(k) {
    dataset <- names(datasets)[k]
    draws <- ccodp_table(dataset, "bootstrap_totals")
    of <- function(method) draws$total[draws$method == method]
    stopifnot(length(of("deviance dispersion")) == cfg$ccodp$nsim,
              length(of("Pearson dispersion")) == cfg$ccodp$nsim)
    p <- density_plot(of("deviance dispersion"),
                      list(of("Pearson dispersion")), ccodp_of(dataset),
                      w, title = datasets[[k]])
    panel(p, x = density_left + (k - 1) * (w + between), w = w, axis_l = 0)
  })
  keys <- rbind(key_series(1, ccodp_label("P"), math = TRUE),
                key_area(ccodp_label("D"), math = TRUE),
                key_line("True reserve"), key_line("ccODP reserve", dashed))
  compose(panels, panel_h, axis_b = x_num_cm, title = title_cm,
          y_title = "Density", y_title_x = density_left - 0.25,
          rows = list(row_title(density_title)), keys = keys, key_rows = 2)
}

bccnn_bootstrap_figure <- function(dataset, panel_h = 6.0) {
  draws <- lapply(names(variants), function(v) {
    bccnn_table(dataset, paste0(v, "_bootstrap_totals"))
  })
  of <- function(d, method) d$total[d$method == method]
  curves <- lapply(draws, of, method = "bCCNN, deviance dispersion")
  stopifnot(sapply(curves, length) == cfg$bccnn$bootstrap$nsim)
  w <- fig_w - density_left - density_right
  p <- density_plot(of(draws[[1]], "ccODP, deviance dispersion"), curves,
                    ccodp_of(dataset), w)
  keys <- rbind(
    do.call(rbind, lapply(seq_along(variants), function(k) {
      key_series(k, variant_lab[k])
    })),
    key_area(ccodp_label("D"), math = TRUE),
    key_line("True reserve"), key_line("ccODP reserve", dashed)
  )
  compose(list(panel(p, x = density_left, w = w, axis_l = 0)), panel_h,
          axis_b = x_num_cm, y_title = "Density",
          y_title_x = density_left - 0.25,
          rows = list(row_title(density_title)), keys = keys)
}

deviance_figure <- function(dataset, panel_h = 5.0, window = 25,
                            between = 1.25, right = 0.45) {
  last_year <- cfg$datasets[[dataset]]$n_dev - 1
  shown <- list(
    list(variant = "claim_level_split_refit",
         title = "Claim-level split (validation half)"),
    list(variant = "rolling_origin_partition",
         title = paste0("Rolling origin (final partition, ", tau, " = ",
                        last_year, ")"))
  )
  w <- (fig_w - left_cm - between - right) / 2
  faint <- tint(orange, 0.45)
  panels <- lapply(seq_along(shown), function(k) {
    run <- history_of(dataset, shown[[k]]$variant)
    h <- run$epochs
    last <- max(h$epoch)
    h$vali_mean <- as.numeric(stats::filter(h$vali_rel, rep(1 / window, window),
                                            sides = 2))
    truth <- "truth_rel" %in% names(h)
    limits <- padded(c(h$train_rel, h$vali_rel, if (truth) h$truth_rel, 0))
    ticks <- round_ticks(limits, 6)
    side <- if (run$best > 0.8 * last) -1 else 1
    p <- ggplot(h, aes(x = epoch)) +
      geom_line(aes(y = vali_rel), colour = faint, linewidth = lwd_pt(0.5)) +
      ccodp_line(0) +
      geom_vline(xintercept = run$best, colour = mark_grey,
                 linewidth = lwd_pt(0.9), linetype = dashed)
    if (truth) {
      p <- p + geom_line(aes(y = truth_rel), colour = green,
                         linewidth = lwd_pt(0.7))
    }
    p <- p +
      geom_line(aes(y = train_rel), colour = blue, linewidth = lwd_pt(0.9)) +
      geom_line(data = h[!is.na(h$vali_mean)], aes(y = vali_mean),
                colour = orange, linewidth = lwd_pt(1.5)) +
      annotate("text", x = run$best + side * 0.015 * last,
               y = limits[2] - 0.02 * diff(limits),
               label = paste0("t* = ", run$best), hjust = (1 - side) / 2,
               vjust = 1, family = font_family, size = font_pt / .pt) +
      epoch_axis(last) +
      scale_y_continuous(limits = limits, breaks = ticks,
                         labels = pct(ticks, tick_digits(ticks)),
                         expand = c(0, 0)) +
      labs(title = shown[[k]]$title) + theme_ch11()
    panel(p, x = left_cm + (k - 1) * (w + between), w = w,
          axis_l = if (k == 1) left_cm - ylab_cm else between)
  })
  keys <- rbind(
    key_series(1, "Training deviance (no dropout)", linetype = "solid"),
    key_line("Validation deviance (per epoch)", colour = faint),
    key_line(paste0("Validation deviance (", window, "-epoch average)"),
             colour = orange, linewidth = lwd_pt(1.5)),
    key_series(3, "True lower triangle deviance", linetype = "solid"),
    key_line("ccODP start (0%)", dashed),
    key_line("Lowest validation deviance (t*)", dashed, colour = mark_grey)
  )
  note <- paste("The deviance on the true lower triangle (right panel) is a",
                "diagnostic only: the lower triangle is not known at the",
                "valuation date.")
  compose(panels, panel_h, axis_b = x_num_cm, title = title_cm,
          y_title = "Change from the ccODP start (%)",
          rows = list(row_title(epoch_title)), notes = note_lines(note),
          keys = keys)
}

reserve_path_figure <- function(dataset, panel_h = 5.6, right = 0.45) {
  run <- history_of(dataset, "rolling_origin_partition")
  h <- run$epochs
  ccodp <- ccodp_of(dataset)
  limits <- padded(c(h$truth_pred, ccodp$true, ccodp$reserve))
  p <- ggplot() +
    geom_vline(xintercept = run$best, colour = mark_grey,
               linewidth = lwd_pt(0.9), linetype = dashed) +
    geom_line(data = h, aes(x = epoch, y = truth_pred), colour = green,
              linewidth = lwd_pt(0.8)) +
    true_line(ccodp$true) + ccodp_line(ccodp$reserve) +
    epoch_axis(max(h$epoch)) +
    scale_y_continuous(limits = limits, breaks = round_ticks(limits, 8),
                       labels = num, expand = c(0, 0)) +
    theme_ch11()
  keys <- rbind(
    key_series(3, "Reserve of the partition network", linetype = "solid"),
    key_empty(1), key_empty(2),
    key_line(paste0("True reserve (", num(ccodp$true, 1), " million)")),
    key_line(paste0("ccODP (", num(ccodp$reserve, 1), " million)"), dashed),
    key_line(paste0("Lowest validation deviance (t* = ", run$best, ")"),
             dashed, colour = mark_grey)
  )
  compose(list(panel(p, w = fig_w - left_cm - right)), panel_h,
          axis_b = x_num_cm, y_title = "Predicted reserve (millions)",
          rows = list(row_title(epoch_title)), keys = keys)
}

origin_bias_figure <- function(dataset, panel_h = 6.0) {
  by_year <- lapply(names(variants), function(v) {
    d <- bccnn_table(dataset, paste0(v, "_by_origin"),
                     colClasses = list(character = "origin"))
    d <- d[d$origin != "total"]
    d$year <- as.integer(d$origin) - 1
    d
  })
  stopifnot(sapply(by_year, function(d) {
    all(d$year == by_year[[1]]$year) &&
      isTRUE(all.equal(d$bias_CL, by_year[[1]]$bias_CL))
  }))
  ccodp <- data.frame(x = by_year[[1]]$year, y = by_year[[1]]$bias_CL)
  bccnn <- rbindlist(lapply(seq_along(by_year), function(k) {
    data.table(x = by_year[[k]]$year, y = by_year[[k]]$bias_bCCNN, series = k)
  }))
  limits <- padded(c(ccodp$y, bccnn$y, 0))
  years <- range(ccodp$x)
  p <- ggplot() + true_line(0) +
    geom_line(data = ccodp, aes(x = x, y = y), colour = "black",
              linewidth = lwd_pt(0.9)) +
    geom_point(data = ccodp, aes(x = x, y = y), shape = 23, fill = "white",
               colour = "black", size = 2.3, stroke = 0.6)
  for (k in seq_along(by_year)) {
    p <- p + geom_line(data = bccnn[bccnn$series == k], aes(x = x, y = y),
                       colour = series_colour[k], linetype = series_line[k],
                       linewidth = lwd_pt(1.1))
  }
  p <- p + series_points(bccnn, smaller = -0.3) +
    scale_x_continuous(limits = years + c(-0.6, 0.6),
                       breaks = years[1]:years[2], expand = c(0, 0)) +
    scale_y_continuous(limits = limits, breaks = round_ticks(limits, 8),
                       labels = num, expand = c(0, 0)) +
    theme_ch11()
  keys <- rbind(
    do.call(rbind, lapply(seq_along(variants), function(k) {
      key_series(k, variant_lab[k], marker = TRUE)
    })),
    key_diamond("ccODP", line = TRUE), key_line("True reserve (no bias)")
  )
  compose(list(panel(p)), panel_h, axis_b = x_num_cm,
          y_title = "Reserve bias (millions)",
          rows = list(row_title("Accident year")), keys = keys)
}

triangle_figure <- function(dataset, left = 1.75, right = 0.60,
                            between = 0.45, bar_h = 0.28) {
  n <- length(variants)
  w <- (fig_w - left - right - (n - 1) * between) / n
  x_of <- function(k) left + (k - 1) * (w + between)
  stopifnot("a title reaches beyond the figure" =
              x_of(n) + w / 2 + text_width(variant_title[n]) / 2 <= fig_w)
  ramp <- grDevices::colorRamp(diverging, space = "rgb")
  colour_of <- function(z) rgb(ramp((z + 1) / 2), maxColorValue = 255)
  cells <- lapply(names(variants), function(v) {
    mu <- function(model) {
      m <- bccnn_table(dataset, paste0(v, "_mu_", model))
      as.matrix(m[, -1, with = FALSE])
    }
    100 * (mu("bCCNN") / mu("ccODP") - 1)
  })
  years <- nrow(cells[[1]])
  labelled <- unique(c(seq(0, years - 1, by = 5), years - 1))
  i <- seq_len(years - 1)
  edge <- data.frame(x = years - 0.5 - c(0, rep(i, each = 2)),
                     y = c(rep(i, each = 2), years) - 0.5)
  maps <- lapply(seq_len(n), function(k) {
    rel <- cells[[k]]
    stopifnot(dim(rel) == years)
    d <- data.frame(x = as.vector(col(rel)) - 1, y = as.vector(row(rel)) - 1,
                    fill = colour_of(as.vector(rel) / max(abs(rel))))
    p <- ggplot() +
      geom_raster(data = d, aes(x = x, y = y, fill = fill)) +
      scale_fill_identity() +
      geom_path(data = edge, aes(x = x, y = y), colour = "black",
                linewidth = lwd_pt(0.8), linejoin = "mitre") +
      scale_x_continuous(limits = c(-0.5, years - 0.5), breaks = labelled,
                         expand = c(0, 0)) +
      scale_y_reverse(limits = c(years - 0.5, -0.5), breaks = labelled,
                      expand = c(0, 0)) +
      labs(title = variant_title[k]) + theme_ch11()
    if (k > 1) p <- p + theme(axis.text.y = element_blank())
    panel(p, x = x_of(k), w = w, axis_l = if (k == 1) left - ylab_cm else 0)
  })
  bars <- list(
    height = bar_h + x_num_cm,
    draw = function(y, centre) {
      lapply(seq_len(n), function(k) {
        most <- max(abs(cells[[k]]))
        shades <- matrix(colour_of(seq(-1, 1, length.out = 256)), nrow = 1)
        label <- function(ticks) pct(ticks, tick_digits(ticks))
        ticks <- fitted_ticks(c(-most, most), w, label, gap = 0.08,
                              beyond = between / 2 - 0.05)
        p <- ggplot() +
          annotation_raster(shades, xmin = -most, xmax = most, ymin = 0,
                            ymax = 1, interpolate = TRUE) +
          scale_x_continuous(limits = c(-most, most), breaks = ticks,
                             labels = label(ticks), expand = c(0, 0)) +
          scale_y_continuous(limits = c(0, 1), breaks = NULL,
                             expand = c(0, 0)) +
          theme_ch11()
        place(panel_table(p, w, bar_h, 0, x_num_cm, 0), x_of(k), y, w,
              bar_h + x_num_cm)
      })
    }
  )
  note <- c(paste("Colour: mean of the cell under the bCCNN relative to the",
                  "ccODP (bCCNN / ccODP \u2212 1)."),
            paste("The stepped line ends the observed upper triangle; the",
                  "cells below it form the reserve."))
  centre <- (left + fig_w - right) / 2
  compose(maps, panel_h = w, axis_b = x_num_cm - 0.06, title = title_cm,
          y_title = "Accident year",
          rows = list(row_labels(rep("Development year", n),
                                 x_of(seq_len(n)) + w / 2),
                      row_gap(0.12), bars),
          notes = note_lines(note, 2 * (fig_w - centre) - 0.1))
}

grid_bias_figure <- function(dataset, scale, step = NULL, start = NULL,
                             ticks = NULL, panel_h = 6.6, names_cm = 2.25) {
  means <- grid_means(dataset)
  nagging <- grid_nagging(dataset)
  ccodp <- ccodp_of(dataset)
  strip <- function(d) {
    (as.integer(d$rule) - 1) * (length(optimisers) + 0.6) +
      as.integer(d$optimizer)
  }
  shown <- means[is.finite(means$bias)]
  shown$series <- as.integer(shown$hidden)
  shown$x <- strip(shown) + (shown$series - (length(designs) + 1) / 2) * 0.2 +
    ave(shown$bias, shown$rule, shown$optimizer, shown$hidden,
        FUN = function(b) strip_offsets(length(b), 0.07))
  shown$y <- shown$bias
  marked <- nagging[is.finite(nagging$bias)]
  marked$x <- strip(marked)
  marked$y <- marked$bias
  strips <- unique(data.frame(rule = means$rule, optimizer = means$optimizer))
  strips$x <- strip(strips)
  xlim <- range(strips$x) + c(-0.6, 0.6)
  between <- (tapply(strips$x, strips$rule, max)[-length(rules)] +
                tapply(strips$x, strips$rule, min)[-1]) / 2
  axis <- bias_axis(scale, c(shown$y, marked$y, 0, ccodp$bias), panel_h, step,
                    start, ticks)
  p <- ggplot() +
    geom_vline(xintercept = between, colour = grid_grey,
               linewidth = lwd_pt(0.5)) +
    true_line(0) + ccodp_line(ccodp$bias) + series_points(shown) +
    diamond_points(marked) +
    scale_x_continuous(breaks = strips$x,
                       labels = opt_lab[as.character(strips$optimizer)],
                       limits = xlim, expand = c(0, 0)) +
    axis$scale + theme_ch11() + x_text_45()
  keys <- rbind(
    do.call(rbind, lapply(seq_along(designs), function(k) {
      key_marker(k, design_lab[k])
    })),
    if (length(designs) < 4) key_empty(1),
    key_diamond(paste0("Nagging predictor (", grid_cfg$seeds, " seeds)")),
    key_line("True reserve (0%)"),
    key_line(paste0("ccODP (", pct(ccodp$bias, 1), ")"), dashed)
  )
  note <- c(paste("Each marker is the mean of the", grid_cfg$seeds,
                  "seeds of one combination of the grid."),
            paste0("Nagging predictor: (", established$hidden_lab,
                   ") network with ", established$activation, ", dropout ",
                   established$dropout, " and full batches."),
            failed_note(means))
  centres <- tapply(strips$x, strips$rule, mean)
  compose(list(panel(p)), panel_h, axis_b = names_cm, y_title = axis$title,
          rows = list(
            row_labels(rules, left_cm + (centres - xlim[1]) / diff(xlim) *
                         panel_w, height = 0.50),
            row_title("Stopping rule and optimiser")
          ),
          notes = note_lines(note), keys = keys, key_rows = 4)
}

grid_scatter_figure <- function(dataset, panel_h = 4.6, between = 1.15,
                                right = 0.30) {
  means <- grid_means(dataset)
  ccodp <- ccodp_of(dataset)
  n <- length(rules)
  w <- (fig_w - left_cm - (n - 1) * between - right) / n
  scored <- means[is.finite(means$bias) & is.finite(means$test_loss)]
  far <- scored$test_loss > exploded * ccodp$test_loss
  shown <- scored[!far]
  shown$series <- as.integer(shown$optimizer)
  shown$x <- shown$test_loss
  shown$y <- shown$bias
  panels <- lapply(seq_len(n), function(k) {
    d <- shown[as.integer(shown$rule) == k]
    xlim <- padded(c(d$x, ccodp$test_loss), 0.06)
    ylim <- padded(c(d$y, 0, ccodp$bias), 0.06)
    x_label <- function(ticks) num(ticks, tick_digits(ticks))
    x_ticks <- fitted_ticks(xlim, w, x_label, size = font_small)
    y_ticks <- round_ticks(ylim, 6)
    p <- ggplot() + true_line(0) + ccodp_line(ccodp$bias) +
      ccodp_line(ccodp$test_loss, across = FALSE) +
      series_points(d, smaller = 0.25) +
      scale_x_continuous(limits = xlim, breaks = x_ticks,
                         labels = x_label(x_ticks),
                         expand = c(0, 0)) +
      scale_y_continuous(limits = ylim, breaks = y_ticks,
                         labels = pct(y_ticks, tick_digits(y_ticks)),
                         expand = c(0, 0)) +
      labs(title = rules[[k]]) + theme_ch11(font_small)
    panel(p, x = left_cm + (k - 1) * (w + between), w = w,
          axis_l = if (k == 1) left_cm - ylab_cm else between)
  })
  keys <- rbind(
    do.call(rbind, lapply(seq_along(optimisers), function(k) {
      key_marker(k, opt_lab[[optimisers[k]]])
    })),
    key_line("True reserve (0%)"),
    key_line(paste0("ccODP (bias ", pct(ccodp$bias, 1), ", test deviance ",
                    num(ccodp$test_loss, 2), ")"), dashed)
  )
  note <- c(paste("Each marker is the mean of the", grid_cfg$seeds,
                  "seeds of one combination of the grid."),
            failed_note(means),
            if (any(far)) {
              paste0("Also not shown: ", sum(far), " means with a test ",
                     "deviance above ", exploded, " times that of the ccODP",
                     " (", paste(unique(paste0(
                       opt_lab[as.character(scored$optimizer[far])],
                       " under the ",
                       tolower(rules[as.character(scored$rule[far])])
                     )), collapse = ", "), ": ",
                     num(min(scored$test_loss[far])), " to ",
                     num(max(scored$test_loss[far])), ").")
            })
  compose(panels, panel_h, axis_b = x_num_cm, title = title_cm,
          y_title = "Reserve bias (% of the true reserve)",
          rows = list(row_title("Rolling-origin test deviance per cell")),
          notes = note_lines(note), keys = keys)
}

figures <- list(
  "11.1" = function() ccodp_bootstrap_figure(),
  "11.2" = function() deviance_figure("baseline"),
  "11.3" = function() reserve_path_figure("baseline"),
  "11.4" = function() origin_bias_figure("baseline"),
  "11.5" = function() triangle_figure("baseline"),
  "11.6" = function() grid_bias_figure("baseline", scale_linear(), step = 1),
  "11.7" = function() grid_scatter_figure("baseline"),
  "11.8" = function() bccnn_bootstrap_figure("baseline"),
  "11.9" = function() deviance_figure("superimposed_inflation"),
  "11.10" = function() reserve_path_figure("superimposed_inflation"),
  "11.11" = function() origin_bias_figure("superimposed_inflation"),
  "11.12" = function() triangle_figure("superimposed_inflation"),
  "11.13" = function() {
    grid_bias_figure("superimposed_inflation", scale_sym_log(2), start = 1)
  },
  "11.14" = function() grid_scatter_figure("superimposed_inflation"),
  "11.15" = function() bccnn_bootstrap_figure("superimposed_inflation"),
  "11.16" = function() deviance_figure("longer_reporting_delay"),
  "11.17" = function() reserve_path_figure("longer_reporting_delay"),
  "11.18" = function() origin_bias_figure("longer_reporting_delay"),
  "11.19" = function() triangle_figure("longer_reporting_delay"),
  "11.20" = function() {
    grid_bias_figure("longer_reporting_delay", scale_sym_log(4),
                     ticks = c(0:4, 6, 10))
  },
  "11.21" = function() grid_scatter_figure("longer_reporting_delay"),
  "11.22" = function() bccnn_bootstrap_figure("longer_reporting_delay")
)

chosen <- commandArgs(trailingOnly = TRUE)
if (length(chosen) == 0) chosen <- names(figures)
stopifnot("unknown figure number" = chosen %in% names(figures),
          "no saved tables: RUN_ROOT is the folder with output/" =
            dir.exists(data_dir("tables", names(datasets))))
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
for (number in chosen) {
  file <- save_figure(figures[[number]], number)
  cat("Figure", number, "->", file, "\n")
}
