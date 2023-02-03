import PhotoSwipeLightbox from 'photoswipe/lightbox';
import PhotoSwipeDeepZoom from 'photoswipe-deep-zoom-plugin';
import 'photoswipe/style.css';
import 'tachyons/css/tachyons.min.css';
import './main.css';

const gallery = document.getElementById("gallery")
const sidebar = document.getElementById("sidebar")

const options = {
  gallery: '#gallery',
  children: 'a',
  pswpModule: () => import('/static/photoswipe.esm.min.js'),

  // Recommended PhotoSwipe options for this plugin
  allowPanToNext: false, // prevent swiping to the next slide when image is zoomed
  allowMouseDrag: true, // display dragging cursor at max zoom level
  wheelToZoom: true, // enable wheel-based zoom
  zoom: false, // disable default zoom button
  paddingFn: (viewportSize, itemData, index) => {
    return {
      // check based on slide index
      top: 0,

      // check based on viewport size
      bottom: 0,

      // check based on image size
      left: 0,

      right: document.documentElement.clientWidth - sidebar.offsetLeft
    };
  }

  // getViewportSizeFn: function(options, pswp) {
  //   console.log(document.documentElement.clientWidth);
  //     console.log(sidebar.offsetLeft);


  //   return {
  //     // x: document.documentElement.clientWidth
  //     //     - sidebar.clientWidth
  //     x: sidebar.offsetLeft
  //     ,
  //     y: window.innerHeight
  //   };
  // }
};

const lightbox = new PhotoSwipeLightbox(options);

lightbox.on('uiRegister', function() {
  lightbox.pswp.ui.registerElement({
    name: 'comment-button',
    ariaLabel: 'Show comments',
    order: 20,
    isButton: true,
    html: '💬',
    onClick: (event, el) => {
      const { pswp }  = lightbox;
      console.log (pswp)
      document.body.classList.toggle('sidebar-open');
      // pswp.refreshSlideContent(pswp.currSlide.index);
      // const index = pswp.currSlide.index
      //pswp.destroy()
    }
  });
});

const create_remark42 = (remark_config, root)  => {
  const components = remark_config.components;
  for (var i = 0; i < components.length; i++) {
    var script = document.createElement('script');
    var m = 'noModule' in script;
    var e = m ? '.mjs' : '.js';
    m && (script.type = 'module');
    script.async = true;
    script.defer = true;
    script.src = remark_config.host + '/web/' + components[i] + e;
    root.appendChild(script);
  }
}

let set_remark_config = (title, url) => {
  var remark_config = {
    host: 'http://localhost:8080',
    site_id: 'photocaml',
    components: ['embed'],
    //max_shown_comments: 100,
    theme: 'light',
    page_title: title,
    url: url,
    locale: 'fr',
    show_email_subscription: false,
    simple_view: true,
    no_footer: true
  }

  window.remark_config = remark_config;
}

set_remark_config ("content.data.alt", "content.data.src");
create_remark42(remark_config, sidebar)

lightbox.on('contentActivate', ({ content }) => {
  // Show correct comments
  set_remark_config (content.data.alt, content.data.src);
  const remark42 = window.REMARK42
  if (remark42) {
    remark42.destroy()
    remark42.createInstance(window.remark_config)
  }
});

lightbox.on('closingAnimationStart', () => {
  document.body.classList.remove('sidebar-open');
});

const _deepZoomPlugin = new PhotoSwipeDeepZoom(lightbox, {
  // deep zoom plugin options, for example:
  tileSize: 254,
  tileOverlap: 1
});


function shuffleArray(array) {
  for (let i = array.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [array[i], array[j]] = [array[j], array[i]];
  }
}


lightbox.on('uiRegister', function() {
  lightbox.pswp.ui.registerElement({
    name: 'comment-button',
    ariaLabel: 'Start slideshow',
    order: 0,
    isButton: true,
    html: '📽️',
    onClick: (event, el) => {
      const pswp = lightbox.pswp;

      const next = (i, order) => {
        console.log("Showing slide", order[i])
        pswp.goTo(order[i]);
        if (i < order.length) {
          setTimeout(() => next(i+1, order), 4000)
        }

      }

      const start_slideshow = () => {
        const total = gallery.childNodes.length - 1
        const order = Array(total).fill().map((x,i)=>i)
        shuffleArray(order)
        next(0, order)
        // order.forEach(i => console.log(i));
      }

      start_slideshow ()
    }
  });
});

// lightbox.on('afterInit', () => {
//   const pswp = lightbox.pswp;

//   const next = (i, order) => {
//     console.log("Showing slide", order[i])
//     pswp.goTo(order[i]);
//     if (i < order.length) {
//       setTimeout(() => next(i+1, order), 2000)
//     }

//   }

//   const start_slideshow = () => {
//     const total = gallery.childNodes.length - 1
//     const order = Array(total).fill().map((x,i)=>i)
//     shuffleArray(order)
//     next(0, order)
//     // order.forEach(i => console.log(i));
//   }

//   document.getElementById("slideshow").addEventListener("click", start_slideshow);
// })

lightbox.init();


