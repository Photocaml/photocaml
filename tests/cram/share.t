  $ mkdir data
  $ photocaml scan --seed 0 --log-level=info --library-root=test_library 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder test_library/, library folder is test_library/
         database  INFO Expected/Current schema version 3/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  otocaml.scanner  INFO Found new image with path local_user/album1/DSC_1265.JPG
  l.model.account  INFO Successfully created new user: "local_user"
  aml.model.album  INFO Creating album local_user/album1/
  otocaml.scanner  INFO Processing image local_user/album1/DSC_1265.JPG
  
  **: 01:25:39.781: ignoring trellis_quant
  
  **: 01:25:39.782: ignoring optimize_scans
  
  **: 01:25:39.782: ignoring quant_table
  l.process_queue  INFO 0 tasks remaining

  $ photocaml db list-shares
  Share key:	Album name:
  6F923D6F-6809-4DF1-8EC1-E2D224106974	album1

  $ photocaml --single --seed 1 --port=54236 --log-level=info 2>&1 &
  03.08.25 23:25:40.100                       Running at http://localhost:54236
  03.08.25 23:25:40.100                       Type Ctrl+C to stop
  03.08.25 23:25:41.100    dream.logger  INFO REQ 1 GET /share/6F923D6F-6809-4DF1-8EC1-E2D224106974 ::1:43084 fd 6 curl/8.15.0
  03.08.25 23:25:41.101        database  INFO REQ 1 Expected/Current schema version 3/3
  03.08.25 23:25:41.101 -crypto-rng-lwt  WARN REQ 1 Mirage_crypto_rng.default_generator has already been set (but not via Mirage_crypto_rng_lwt.initialize). Please check that this is intentional
  03.08.25 23:25:41.130    dream.router ERROR REQ 1 Dream.param: missing path parameter "item_key"
  03.08.25 23:25:41.152 photocaml.share  INFO REQ 1 Found images: "DSC_1265.JPG"
  03.08.25 23:25:41.153 aml.server_main  INFO REQ 1 Single mode, shutting down after the first request.
  03.08.25 23:25:41.153    dream.logger  INFO REQ 1 200 in 52473 μs
  03.08.25 23:25:41.153 aml.server_main  INFO Waiting for tasks to finish before exiting.
  $ PID=$!

  $ curl http://localhost:54236/share/6F923D6F-6809-4DF1-8EC1-E2D224106974 \
  > --retry 50 --retry-delay 1 --retry-connrefused
    % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                   Dload  Upload   Total   Spent    Left  Speed
  
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0
  curl: (7) Failed to connect to localhost port 54236 after 0 ms: Could not connect to server
  Warning: Problem : connection refused. Will retry in 1 second. 50 retries left.
  
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0<!DOCTYPE html>
  <html xmlns="http://www.w3.org/1999/xhtml"><head><title>Photocaml</title><link rel="stylesheet" href="/static/_album.css"/><meta name="viewport" content="width=device-width, initial-scale=1"/></head><body data-share-key="6F923D6F-6809-4DF1-8EC1-E2D224106974"><nav class="navbar has-shadow" role="navigation" aria-label="main navigation"><div class="navbar-brand"><a class="navbar-item" href="/"><img src="/static/images/aperture.svg" alt="Photocaml logo" class="brand-logo"/></a><span class="navbar-right-now"></span><a class="navbar-item navbar-title"><h1 class="title">album1</h1></a><span class="navbar-right-now"></span><div class="navbar-item"><div id="drop-sort" class="dropdown is-hoverable icons-dropdown"><div class="field has-addons dropdown-trigger"><p class="control"><button class="button is-static"><span class="icon is-small"><img src="/static/icons/sort-clock-ascending-outline.svg" alt="sort-clock-ascending-outline"/></span></button></p><p class="control"><button class="button static"><span class="icon is-small"><img src="/static/icons/chevron-down.svg" alt="Select sort"/></span></button></p></div><div class="dropdown-menu" role="menu"><div class="dropdown-content"><a class="dropdown-item" data-id="sort-clock-ascending"><img src="/static/icons/sort-clock-ascending-outline.svg" alt="sort-clock-ascending-outline"/></a><a class="dropdown-item" data-id="sort-clock-descending"><img src="/static/icons/sort-clock-descending-outline.svg" alt="sort-clock-descending-outline"/></a><a class="dropdown-item" data-id="shuffle"><img src="/static/icons/shuffle-variant.svg" alt="shuffle-variant"/></a></div></div></div></div></div><div class="navbar-menu"><div class="navbar-item"><button id="share_btn" class="button"><strong>Partager</strong></button></div><div class="navbar-item"><a href="/signin"><button class="button is-light">Sign-in</button></a></div></div></nav><section class="section fixed top-0 bottom-0 right-0 w5-l bg-white" id="sidebar"><div class="box is-flex is-flex-direction-column"><div class="tabs is-centered is-large"><ul><li class=""><a><span class="icon"><img src="/static/icons/information-outline.svg" alt="Onglet informations" width="32"/></span></a></li><li class="is-active"><a><span class="icon"><img src="/static/icons/comment-text.svg" alt="Onglet commentaires" width="32"/></span></a></li><li class=""><a><span class="icon"><img src="/static/icons/face-man-shimmer.svg" alt="Onglet retouches" width="32"/></span></a></li></ul></div><div class="is-flex-grow-1" style="overflow-y: auto;"><div class="block"><form class="block" id="f_comment_post"><input name="dream.csrf" type="hidden" value="AH5sSW9VDAWdc0jLTsiOWnaD6bHZhhspHL-K-wsWReKc--_TjD6MEvRwRxivmlFqtf0uJGiJ-iXo1CyyLmVvCPO1S_60yJV7nUP5bVv3YuoJ"/><div class="field"><div class="control"><input class="input" id="f_body" name="f_body" placeholder="Un commentaire vaut mieux que deux tu l'auras"/></div></div><div class="field is-grouped"><div class="control has-icons-left is-expanded"><input class="input" id="f_username" name="f_username" type="text" placeholder="Pseudonyme" value=""/><span class="icon is-small is-left"><img src="/static/icons/incognito.svg" alt="Username field" style="width:1.5rem;"/></span></div><div class="control"><input id="f_submit" type="button" class="button is-link" value="Envoyer"/></div></div></form></div><div class="block" id="alerts"></div><div id="item_comments_container"></div><template id="t_alert"><div class="message is-danger"><div class="alert-body message-body"></div></div></template></div></div></section><section class="section"><div class="columns"><div class="column is-four-fifths"><div id="gallery" class="pswp-gallery pswp-gallery--single-column"><a id="thumb-00000000-0003-7DFB-B753-81143493D387" class="pswp-gallery__item item item-horizontal" href="/store/00000000-0003-7DFB-B753-81143493D387/full" target="_blank" data-img-key="00000000-0003-7DFB-B753-81143493D387" data-cropped="true" data-pswp-width="1600" data-pswp-height="1065" data-pswp-max-width="6048" data-pswp-max-height="4024" data-pswp-tile-type="deepzoom" 
100  5069  100  5069    0     0  96078      0 --:--:-- --:--:-- --:--:-- 97480
  data-pswp-tile-url="/store/00000000-0003-7DFB-B753-81143493D387/tiles/{x}/{y}/{z}" data-pswp-tile-size="254" data-pswp-tile-overlap="1" data-pswp-max-zoom-width="24192"><img src="/store/00000000-0003-7DFB-B753-81143493D387/thumb" alt="Thumbnail" class="thumb item-horizontal" loading="lazy"/></a></div></div><div class="column"><div class="panel"><p class="panel-heading">Derniers commentaires</p></div></div></div></section><div id="photoswipe"></div><script>window.slides_data = 'hJWmvgAAAPMAAAAIAAAAUQAAADagCAAAOwAJJDAwMDAwMDAwLTAwMDMtN0RGQi1CNzUzLTgxMTQzNDkzRDM4NwkwL3N0b3JlLzAwMDAwMDAwLTAwMDMtN0RGQi1CNzUzLTgxMTQzNDkzRDM4Ny9mdWxsAQZAAQQpCTEvc3RvcmUvMDAwMDAwMDAtMDAwMy03REZCLUI3NTMtODExNDM0OTNEMzg3L3RodW1iKGRlZXB6b29tCT0vc3RvcmUvMDAwMDAwMDAtMDAwMy03REZCLUI3NTMtODExNDM0OTNEMzg3L3RpbGVzL3t4fS97eX0ve3p9AQD+QQEXoAEPuAFegCR0cnVlQEA='</script><script src="/static/_album.js" type="module"></script><script src="/static/album_js.bc.js" type="module"></script></body></html>
100  5069  100  5069    0     0  96482      0 --:--:-- --:--:-- --:--:-- 97480
100  5069  100  5069    0     0  94623      0 --:--:-- --:--:-- --:--:-- 95641
100  5069  100  5069    0     0  95947      0 --:--:-- --:--:-- --:--:-- 97480
100  5069  100  5069    0     0  95809      0 --:--:-- --:--:-- --:--:-- 97480
100  5157  100  5157    0     0  1090k      0 --:--:-- --:--:-- --:--:-- 1259k
100  5157  100  5157    0     0   873k      0 --:--:-- --:--:-- --:--:-- 1007k
100  1104  100  1104    0     0   160k      0 --:--:-- --:--:-- --:--:--  359k
100  1104  100  1104    0     0   149k      0 --:--:-- --:--:-- --:--:--  539k
100  1104  100  1104    0     0   126k      0 --:--:-- --:--:-- --:--:--  359k
