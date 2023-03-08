import PhotoSwipeLightbox from 'photoswipe/lightbox';
import PhotoSwipeDeepZoom from 'photoswipe-deep-zoom-plugin';
import 'photoswipe/style.css';
import 'tachyons/css/tachyons.min.css';
import 'bulma/css/bulma.min.css';
import './main.css';

const gallery = document.getElementById("gallery")
const sidebar = document.getElementById("sidebar")

const portrait = () => window.innerHeight > window.innerWidth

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
  getViewportSizeFn: function(options, pswp) {
    if (portrait()) {
      return {
        x: window.innerWidth,
        y: sidebar.offsetTop
      };
    }
    return {
      x: sidebar.offsetLeft,
      y: window.innerHeight
    };
  }
};

const lightbox = new PhotoSwipeLightbox(options);

let trigger_resize = () => {
  window.dispatchEvent(new Event('resize'));
}

sidebar.addEventListener('transitionend', () => {
  trigger_resize ();
});

lightbox.on('uiRegister', function() {
  lightbox.pswp.ui.registerElement({
    name: 'comment-button',
    ariaLabel: 'Show comments',
    order: 20,
    isButton: true,
    html: '💬',
    onClick: _ => document.body.classList.toggle('sidebar-open')
  });
});

lightbox.on('change', () => {
  document.getElementById('comments_frame').src =
    `/comments/form/${pswp.currSlide.data.element.dataset.imgKey}`;
});


lightbox.on('destroy', () => {
  // PhotoSwipe is fully closed, destroy everything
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
