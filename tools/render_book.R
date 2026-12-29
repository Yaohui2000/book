#!/usr/bin/env Rscript
# Render the Chinese bookdown edition as GitBook HTML.
#
# Per 技术方案 §6.1, analysis code chunks are NOT re-run (eval=FALSE):
# re-running 2020-era Bioconductor code would require the full package
# stack and dead data URLs, and figures ship as static files in the repo.
# The opts_hook below re-enables evaluation only for chunks that call
# knitr::include_graphics(), so static figure images are kept in the output.

args <- commandArgs(trailingOnly = FALSE)
file_arg <- grep("^--file=", args, value = TRUE)
if (length(file_arg)) {
  script_dir <- dirname(normalizePath(sub("^--file=", "", file_arg)))
  setwd(file.path(script_dir, ".."))
}

knitr::opts_chunk$set(eval = FALSE)

knitr::opts_hooks$set(eval = function(options) {
  code <- paste(options$code, collapse = "\n")
  options$eval <- grepl("include_graphics", code)
  options
})

bookdown::render_book("index.Rmd", "bookdown::gitbook")
