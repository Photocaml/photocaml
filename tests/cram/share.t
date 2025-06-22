  $ photocaml scan --deterministic --log-level=info --library-root=test_library 2>&1 |
  > cut -f 3- -d\ 
  otocaml.scanner  INFO Scanning folder ./, library folder is data/
         database  INFO Expected/Current schema version 3/0
         database  INFO Migrating to schema version 1
         database  INFO Migrating to schema version 2
         database  INFO Migrating to schema version 3
  aml.model.album  INFO Creating album data/album1/
  album1/
  otocaml.scanner  INFO New share: "233522CA-CD6D-4B1F-A6EA-D0D45385190F" -> album1/
  aml.model.album  INFO Creating album data/
  ./
  otocaml.scanner  INFO New share: "C1BEC8F0-F456-41F2-82D5-8F766842F965" -> ./
  photocaml.cache  INFO Creating "DSC_1265_thumbs.jpg" in cache
         database  INFO Provisioning database

  $ photocaml --single --deterministic --port=54236 --log-level=info 2>&1 &
  11.02.25 15:38:16.441                  WARN Current LWT version lacks support for the 'libev' backend. Running this server with the 'select' backend is not recommended due to the ge number of file descriptors used. You should check that lwt is built with libev support. See https://github.com/ocsigen/lwt/issues/740
  11.02.25 15:38:16.441      dream.http  WARN Dream.run: ~adjust_terminal is deprecated
  11.02.25 15:38:16.441                       Running at http://localhost:54236
  11.02.25 15:38:16.441                       Type Ctrl+C to stop
  11.02.25 15:38:17.457    dream.logger  INFO REQ 1 GET /share/233522CA-CD6D-4B1F-A6EA-D0D45385190F ::1:61284 curl/8.7.1
  11.02.25 15:38:17.459        database  INFO REQ 1 Expected/Current schema version 3/3
  11.02.25 15:38:17.459 -crypto-rng-lwt  WARN REQ 1 Mirage_crypto_rng.default_generator has already been set (but not via Mirage_crypto_rng_lwt.initialize). Please check that this is intentional
  11.02.25 15:38:17.459    dream.router ERROR REQ 1 Dream.param: missing path parameter "item_key"
  11.02.25 15:38:17.460 photocaml.share  INFO REQ 1 Found images: "DSC_1265"
  11.02.25 15:38:17.461    dream.logger  INFO REQ 1 200 in 3436 μs
  $ PID=$!

  $ sleep 1

  $ curl http://localhost:54236/share/233522CA-CD6D-4B1F-A6EA-D0D45385190F
    % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                   Dload  Upload   Total   Spent    Left  Speed
  
  0     0    0     0    0     0      0      0 --:--:-- --:--:-- --:--:--     0<!DOCTYPE html>
  <html xmlns="http://www.w3.org/1999/xhtml"><head><title>Photocaml</title><link rel="stylesheet" href="/static/_album.css"/><meta name="viewport" content="width=device-width, initial-scale=1"/></head><body data-share-key="233522CA-CD6D-4B1F-A6EA-D0D45385190F"><nav class="navbar has-shadow" role="navigation" aria-label="main navigation"><div class="navbar-brand"><a class="navbar-item" href="/"><img src="/static/images/aperture.svg" alt="Photocaml logo" class="brand-logo"/></a><span class="navbar-right-now"></span><a class="navbar-item navbar-title"><h1 class="title">album1</h1></a><span class="navbar-right-now"></span><div class="navbar-item"><div id="drop-sort" class="dropdown is-hoverable icons-dropdown"><div class="field has-addons dropdown-trigger"><p class="control"><button class="button is-static"><span class="icon is-small"><img src="/static/icons/sort-clock-ascending-outline.svg" alt="sort-clock-ascending-outline"/></span></button></p><p class="control"><button class="button static"><span class="icon is-small"><img src="/static/icons/chevron-down.svg" alt="Select sort"/></span></button></p></div><div class="dropdown-menu" role="menu"><div class="dropdown-content"><a class="dropdown-item" data-id="sort-clock-ascending"><img src="/static/icons/sort-clock-ascending-outline.svg" alt="sort-clock-ascending-outline"/></a><a class="dropdown-item" data-id="sort-clock-descending"><img src="/static/icons/sort-clock-descending-outline.svg" alt="sort-clock-descending-outline"/></a><a class="dropdown-item" data-id="shuffle"><img src="/static/icons/shuffle-variant.svg" alt="shuffle-variant"/></a></div></div></div></div></div><div class="navbar-menu"><div class="navbar-item"><button id="share_btn" class="button"><strong>Partager</strong></button></div><div class="navbar-item"><button class="button is-light" disabled="disabled">Login</button></div></div></nav><section class="section fixed top-0 bottom-0 right-0 w5-l bg-white" id="sidebar"><div class="box is-flex is-flex-direction-column"><div class="tabs is-centered is-large"><ul><li class=""><a><span class="icon"><img src="/static/icons/information-outline.svg" alt="Onglet informations" width="32"/></span></a></li><li class="is-active"><a><span class="icon"><img src="/static/icons/comment-text.svg" alt="Onglet commentaires" width="32"/></span></a></li><li class=""><a><span class="icon"><img src="/static/icons/face-man-shimmer.svg" alt="Onglet retouches" width="32"/></span></a></li></ul></div><div class="is-flex-grow-1" style="overflow-y: auto;"><div class="block"><form class="block" id="f_comment_post"><input name="dream.csrf" type="hidden" value="ACpmjSZeXujxUdnjNo4hfDFUskI5ZHluBSLuslWwnJCZg2cjmBgH4cMAVQPlkY9RaUPa4cFzHeremETu_YXCKkgaYMO5QBvSJzYNUSsyM0eQ"/><div class="field"><div class="control"><input class="input" id="f_body" name="f_body" placeholder="Un commentaire vaut mieux que deux tu l'auras"/></div></div><div class="field is-grouped"><div class="control has-icons-left is-expanded"><input class="input" id="f_username" name="f_username" type="text" placeholder="Pseudonyme" value=""/><span class="icon is-small is-left"><img src="/static/icons/incognito.svg" alt="Username field" style="width:1.5rem;"/></span></div><div class="control"><input id="f_submit" type="button" class="button is-link" value="Envoyer"/></div></div></form></div><div class="block" id="alerts"></div><div id="item_comments_container"></div><template id="t_alert"><div class="message is-danger"><div class="alert-body message-body"></div></div></template></div></div></section><section class="section"><div class="columns"><div class="column is-four-fifths"><div id="gallery" class="pswp-gallery pswp-gallery--single-column"><a id="thumb-087B0770-26FE-4C53-B978-8F3B147DF271" class="pswp-gallery__item item item-horizontal" href="/cache/087B0770-26FE-4C53-B978-8F3B147DF271/DSC_1265_full.jpg" target="_blank" data-img-key="087B0770-26FE-4C53-B978-8F3B147DF271" data-cropped="true" data-pswp-width="1600" data-pswp-height="1065" data-pswp-max-width="6048" data-pswp-max-height="4024" data-pswp-tile-type="d
100  5157  100  5157    0     0  1090k      0 --:--:-- --:--:-- --:--:-- 1259k
  eepzoom" data-pswp-tile-url="/cache/087B0770-26FE-4C53-B978-8F3B147DF271/DSC_1265_files/{z}/{x}_{y}.jpg" data-pswp-tile-size="254" data-pswp-tile-overlap="1" data-pswp-max-zoom-width="24192"><img src="/cache/087B0770-26FE-4C53-B978-8F3B147DF271/DSC_1265_thumbs.jpg" alt="Thumbnail" class="thumb item-horizontal" loading="lazy"/></a></div></div><div class="column"><div class="panel"><p class="panel-heading">Derniers commentaires</p></div></div></div></section><div id="photoswipe"></div><script>window.slides_data = 'hJWmvgAAARsAAAAIAAAAWgAAADqgCAAAOwAJJDA4N0IwNzcwLTI2RkUtNEM1My1COTc4LThGM0IxNDdERjI3MQk9L2NhY2hlLzA4N0IwNzcwLTI2RkUtNEM1My1COTc4LThGM0IxNDdERjI3MS9EU0NfMTI2NV9mdWxsLmpwZwEGQAEEKQk/L2NhY2hlLzA4N0IwNzcwLTI2RkUtNEM1My1COTc4LThGM0IxNDdERjI3MS9EU0NfMTI2NV90aHVtYnMuanBnKGRlZXB6b29tCUovY2FjaGUvMDg3QjA3NzAtMjZGRS00QzUzLUI5NzgtOEYzQjE0N0RGMjcxL0RTQ18xMjY1X2ZpbGVzL3t6fS97eH1fe3l9LmpwZwEA/kEBF6ABD7gBXoAkdHJ1ZUBA'</script><script src="/static/_album.js" type="module"></script><script src="/static/album_js.bc.js" type="module"></script></body></html>
100  5157  100  5157    0     0   873k      0 --:--:-- --:--:-- --:--:-- 1007k
100  1104  100  1104    0     0   160k      0 --:--:-- --:--:-- --:--:--  359k
100  1104  100  1104    0     0   149k      0 --:--:-- --:--:-- --:--:--  539k
100  1104  100  1104    0     0   126k      0 --:--:-- --:--:-- --:--:--  359k


  $ kill $PID
