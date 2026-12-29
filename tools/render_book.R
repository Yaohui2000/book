#!/usr/bin/env Rscript
# Render the Chinese bookdown edition as GitBook HTML.
#
# Per 技术方案 §6.1, analysis code chunks are NOT re-run (eval=FALSE):
# re-running 2020-era Bioconductor code would require the full package
# stack and dead data URLs. Figures come from two static sources:
#
# 1. Chunks calling knitr::include_graphics() -> evaluated as-is.
# 2. Chunks that originally produced plots, whose output PNGs are committed
#    under the per-chapter "*_files/figure-html/" dirs (the same files the
#    upstream Quarto build uses). The opts_hook below swaps the chunk body
#    for an include_graphics() call to the staged copy, so figures keep
#    their chunk label (cross-references still resolve), fig.cap captions
#    and automatic numbering.
#
# The figures are first copied to static_figs/ (git-ignored) because
# bookdown wipes the chapter "*_files" dirs during render. An existing
# static_figs/ is reused: a re-render must not re-stage from wiped dirs.

root <- {
  args <- commandArgs(trailingOnly = FALSE)
  file_arg <- grep("^--file=", args, value = TRUE)
  if (length(file_arg)) {
    script_dir <- dirname(normalizePath(sub("^--file=", "", file_arg)))
    file.path(script_dir, "..")
  } else {
    "."
  }
}
root <- normalizePath(root)
setwd(root)

FIG_EXTS <- "(png|svg|jpg|jpeg|gif)$"
STAGE <- "static_figs"

stage_figures <- function() {
  already <- dir.exists(STAGE) &&
    length(list.files(STAGE, recursive = TRUE, pattern = FIG_EXTS)) > 0
  if (!already) {
    dirs <- list.dirs(root, recursive = FALSE)
    dirs <- dirs[grepl("_files$", basename(dirs)) &
                   !grepl("^(compgenomrReloaded|_book)", basename(dirs))]
    unlink(STAGE, recursive = TRUE)
    dir.create(STAGE, showWarnings = FALSE)
    for (d in dirs) {
      chapter <- sub("_files$", "", basename(d))
      src <- file.path(d, "figure-html")
      if (!dir.exists(src)) next
      files <- list.files(src, pattern = FIG_EXTS)
      if (!length(files)) next
      tgt_dir <- file.path(STAGE, chapter)
      dir.create(tgt_dir, recursive = TRUE, showWarnings = FALSE)
      file.copy(file.path(src, files), tgt_dir)
    }
  }
  fig_map <- list()
  for (f in list.files(STAGE, recursive = TRUE, pattern = FIG_EXTS)) {
    label <- sub("-[0-9]+\\.(png|svg|jpg|jpeg|gif)$", "", basename(f))
    rel <- file.path(STAGE, f)
    fig_map[[label]] <- c(fig_map[[label]], rel)
  }
  cat("staged", sum(lengths(fig_map)), "figure files for",
      length(fig_map), "chunk labels\n")
  fig_map
}

fig_map <- stage_figures()

knitr::opts_chunk$set(eval = FALSE)

knitr::opts_hooks$set(eval = function(options) {
  code <- paste(options$code, collapse = "\n")
  if (grepl("include_graphics", code)) {
    options$eval <- TRUE
    return(options)
  }
  label <- options$label
  files <- fig_map[[label]]
  if (!is.null(label) && !is.null(files)) {
    options$code <- sprintf("knitr::include_graphics(c(%s))",
                            paste0("'", files, "'", collapse = ", "))
    options$eval <- TRUE
  } else {
    options$eval <- FALSE
  }
  options
})

bookdown::render_book("index.Rmd", "bookdown::gitbook")

# bookdown's resource copying may miss the staged figure dirs; copy them in.
if (dir.exists(STAGE)) {
  file.copy(STAGE, "_book", recursive = TRUE, overwrite = TRUE)
}

# bookdown wipes the tracked per-chapter "*_files" figure dirs during
# render (it removes the whole dirs, so they cannot be found on disk);
# restore them from git so the working tree stays clean.
if (dir.exists(".git")) {
  tracked <- system2("git", c("ls-files"), stdout = TRUE)
  fig_paths <- tracked[grepl("_files/figure-html/", tracked) &
                         grepl(FIG_EXTS, tracked)]
  if (length(fig_paths)) {
    system2("git", c("restore", "--", unique(dirname(fig_paths))))
  }
}
