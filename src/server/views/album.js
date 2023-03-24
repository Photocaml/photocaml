import PhotoSwipeLightbox from 'photoswipe/lightbox';
import PhotoSwipeDeepZoom from 'photoswipe-deep-zoom-plugin';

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
    order: 19,
    isButton: true,
    html: '<img src="/static/icons/comment-text.svg" width="29" />',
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


lightbox.on('uiRegister', function() {
  lightbox.pswp.ui.registerElement({
    name: 'diapo-button',
    ariaLabel: 'Start slideshow',
    order: 18,
    isButton: true,
    html: '<img src="/static/icons/play.svg" width="32" />',
    onClick: (event, el) => {
      const pswp = lightbox.pswp;

      // todo: ugly hack. make it stopable. make it once only
      const next = () => {
        pswp.next();
        setTimeout(() => next(), 4000)
      }
      setTimeout(() => next(), 4000)
    }
  });
});

window.lightbox = lightbox;
