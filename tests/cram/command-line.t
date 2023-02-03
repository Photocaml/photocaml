  $ TERM=dumb photocaml --help
  NAME
         photocaml - a tile-enabled photo sharing server
  
  SYNOPSIS
         photocaml [COMMAND] …
  
  COMMANDS
         scan [OPTION]…
             perform a full scan of the data directory and rebuild the cache
  
         serve [OPTION]…
             start a photocaml server
  
  COMMON OPTIONS
         --help[=FMT] (default=auto)
             Show this help in format FMT. The value FMT must be one of auto,
             pager, groff or plain. With auto, the format is pager or plain
             whenever the TERM env var is dumb or undefined.
  
  EXIT STATUS
         photocaml exits with the following status:
  
         0   on success.
  
         123 on indiscriminate errors reported on standard error.
  
         124 on command line parsing errors.
  
         125 on unexpected internal errors (bugs).
  
  $ photocaml scan
