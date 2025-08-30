  $ TERM=dumb photocaml --help
  NAME
         photocaml - a tile-enabled photo sharing server
  
  SYNOPSIS
         photocaml [COMMAND] …
  
  COMMANDS
         db COMMAND …
             db management utilities
  
         scan [OPTION]… [DIR]
             perform a full scan of the data directory and rebuild the cache
  
         serve [OPTION]…
             start a photocaml server
  
  OPTIONS
         --base-url=VAL (absent BASE_URL env)
             Indicates the based url used to access the server. This url should
             not end with a trailing slash. For example
             "https://photos.example.org"
  
         --interface=VAL
             Set the listening network interface. Defaults to "localhost". Use
             "0.0.0.0" to listen on all interfaces.
  
         --library-root=VAL (absent=./library/)
             Path to the root of the photo library.
  
         --log-level=VAL (absent=warn or LOG_LEVEL env)
             Select logging verbosity. Possible values are 'debug', 'info',
             'warning', 'error'. Defaults to 'warning'.
  
         --no-tls
             Run in plain http mode
  
         --port=VAL
             Set the listening port. Defaults to 8080
  
         --seed=VAL
             Fix the seed for random processes such as uuid generation. This is
             useful for testing purposes but should NEVER be used in
             production.
  
         --single
             Tells the server to exit after the first request for debugging
             purposes.
  
  COMMON OPTIONS
         --help[=FMT] (default=auto)
             Show this help in format FMT. The value FMT must be one of auto,
             pager, groff or plain. With auto, the format is pager or plain
             whenever the TERM env var is dumb or undefined.
  
  EXIT STATUS
         photocaml exits with:
  
         0   on success.
  
         123 on indiscriminate errors reported on standard error.
  
         124 on command line parsing errors.
  
         125 on unexpected internal errors (bugs).
  
  ENVIRONMENT
         These environment variables affect the execution of photocaml:
  
         BASE_URL
             See option --base-url.
  
         LOG_LEVEL
             See option --log-level.
  
  $ TERM=dumb photocaml scan --help
  NAME
         photocaml-scan - perform a full scan of the data directory and rebuild
         the cache
  
  SYNOPSIS
         photocaml scan [OPTION]… [DIR]
  
  ARGUMENTS
         DIR (absent DIR env)
             The folder to scan. It must be a subfoldder of the library
  
  OPTIONS
         --library-root=VAL (absent=./library/)
             Path to the root of the photo library.
  
         --log-level=VAL (absent=warn or LOG_LEVEL env)
             Select logging verbosity. Possible values are 'debug', 'info',
             'warning', 'error'. Defaults to 'warning'.
  
         --seed=VAL
             Fix the seed for random processes such as uuid generation. This is
             useful for testing purposes but should NEVER be used in
             production.
  
         --warmup (absent WARMUP env)
             Fully warmup the cache by generating full size images and tiles
  
  COMMON OPTIONS
         --help[=FMT] (default=auto)
             Show this help in format FMT. The value FMT must be one of auto,
             pager, groff or plain. With auto, the format is pager or plain
             whenever the TERM env var is dumb or undefined.
  
  EXIT STATUS
         photocaml scan exits with:
  
         0   on success.
  
         123 on indiscriminate errors reported on standard error.
  
         124 on command line parsing errors.
  
         125 on unexpected internal errors (bugs).
  
  ENVIRONMENT
         These environment variables affect the execution of photocaml scan:
  
         DIR a precise folder to scan
  
         LOG_LEVEL
             See option --log-level.
  
         WARMUP
             See option --warmup.
  
  SEE ALSO
         photocaml(1)
  
