# Features
- Gallery
    - [-] Show album name and info
    - [ ] Display pictures' metadata
    - [ ] Picture name /  description
    - [ ] Picture upload
    - [ ] Websocket for push updates of comments
    - [ ] Videos
    - [-] Change sort order
        - [x] Date-based
        - [x] Random
        - [ ] By comment count
    - [x] Diaporama in sort order
- Accounts and roles
    - [ ] User accounts
    - [ ] Roles and especially admin
    - [ ] Reply-to comments
    - [ ] Check which comments are new
    - [ ] Notification / mails
- Administration
    - [ ] Admin interface
    - [ ] Album creation / edition
- File management
    - [ ] Remove missing files from db when scanning
    - [ ] Detect moved files when scanning
    - [ ] Propose to rename / move files
- DB
    - [ ] Database migration
- Fallbacks
    - [-] Degraded but usable pages in noscript mode...
    - [ ] ...including posting comments ?
    - [ ] A way to export a static version of an album

# Unsatisfactory / need refactoring
- [ ] Handle nicely (prevent user errors) "components" that need both a tyxml
  and a js parts
- [ ] Re-work authentification / authorizations
- [ ] Re-organise "model" and how the sql queries are written. A small DSL ?
- [ ] Make tedious thing like SQL and HTML more modular
- [ ] Enforce clear separation: implem > utils > std
- [ ] Add mli files when it makes sense
- [ ] Split css to take advantage of browser cache
- [x] Use json data to pass images to photoswipe, not html. Now data is used to
  populate the dom and photoswipe read dom when sorting change.
- [x] Use Tyxml for the main index instead of templates

# Others
- [ ] Find a good story for deployment
- [ ] Tests
