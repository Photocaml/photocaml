import PhotoSwipeLightbox from 'photoswipe/lightbox';
import PhotoSwipeDeepZoom from 'photoswipe-deep-zoom-plugin';
import 'photoswipe/style.css';
import 'tachyons/css/tachyons.min.css';
import './main.css';

const gallery = document.getElementById("gallery")

const options = {
  gallery: '#gallery',
  appendToEl: document.querySelector('#photoswipe'),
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

      right: 0 //document.documentElement.clientWidth - sidebar.offsetLeft
    };
  }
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

var template = document.querySelector("#t_sidebar");
var sidebar = false;


lightbox.on('change', () => {
  // photoswipe fully initialized and opening transition is running (if available)
  if(!sidebar) {
    console.log ("Creating sidebar")
    var t_sidebar = document.importNode(template.content, true);
    var target = document.querySelector(".pswp");
    target.appendChild(t_sidebar);
    sidebar = true;

  }
  // todo: code (state) could probably be improved by storing the "node"
  // var img_key = document.getElementById('f_image_key');
  // img_key.value = pswp.currSlide.data.element.dataset.imgKey;
  document.getElementById('comments_frame').src = "http://localhost:8000/comments/form/5F17B4B1-F1B5-492A-A788-6058814DC8B1/D784584A-B4FD-42E7-AD7A-34B6DA0F7512";

});


lightbox.on('destroy', () => {
  // PhotoSwipe is fully closed, destroy everything
  sidebar = false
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


lightbox.init();
