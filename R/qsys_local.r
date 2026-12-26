#' Sequential execution in the current R session
#'
#' Runs all calls in a single chunk without submitting worker jobs.
#'
#' @keywords internal
LOCAL = R6::R6Class("LOCAL",
    inherit = QSys,

    public = list(
        initialize = function(..., verbose=TRUE) {
            if (verbose)
                message("Running sequentially ('LOCAL') ...")
            private$is_cleaned_up = TRUE
        },

        run = function(df, fun, const, export, pkgs, rettype, seed, fail_on_error, verbose) {
            for (pkg in pkgs)
                library(pkg, character.only=TRUE)

            # Share exports with global helpers without writing to the caller's environment
            env = new.env(parent=parent.env(.GlobalEnv))
            for (name in names(export)) {
                obj = export[[name]]
                if (is.function(obj) && identical(environment(obj), .GlobalEnv))
                    environment(export[[name]]) = env
            }
            list2env(export, envir=env)
            if (identical(environment(fun), .GlobalEnv))
                environment(fun) = env
            else if (length(export) && !is.primitive(fun) && !isNamespace(environment(fun)))
                environment(fun) = list2env(export, parent=environment(fun))

            re = work_chunk(df, fun, const, rettype, seed, progress=verbose)
            summarize_result(re$result, length(re$errors), length(re$warnings),
                             re[c("errors", "warnings")], fail_on_error=fail_on_error)
        }
    ),

    cloneable = FALSE
)
