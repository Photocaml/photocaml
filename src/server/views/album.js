import PhotoSwipeLightbox from 'photoswipe/lightbox';
import PhotoSwipeDeepZoom from 'photoswipe-deep-zoom-plugin';

const gallery = document.getElementById("gallery")
const sidebar = document.getElementById("sidebar")

const portrait = () => window.innerHeight > window.innerWidth

const options = {
  gallery: '#gallery',
  appendToEl: document.querySelector('#photoswipe'),
  children: 'div.item',
  counter: false,
  showHideAnimationType: 'zoom',
  pswpModule: () =>
    import('/static/photoswipe.esm.min.js'),

  returnFocus: false,
  bgOpacity: 0.94,

  // Recommended PhotoSwipe options for this plugin
  allowPanToNext: false, // prevent swiping to the next slide when image is zoomed
  allowMouseDrag: true, // display dragging cursor at max zoom level
  wheelToZoom: true, // enable wheel-based zoom
  zoom: false, // disable default zoom button
  getViewportSizeFn: function (options, pswp) {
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
  trigger_resize();
});

lightbox.on('uiRegister', function () {
  lightbox.pswp.ui.registerElement({
    name: 'comment-button',
    ariaLabel: 'Show sidebar',
    order: 18,
    isButton: true,
    html: '<img src="/static/icons/page-next.svg" width="29" />',
    onClick: _ => document.body.classList.toggle('sidebar-open')
  });
});

lightbox.on('uiRegister', function () {
  lightbox.pswp.ui.registerElement({
    name: 'comment-button',
    ariaLabel: 'Toggle Fullscreen',
    order: 19,
    isButton: true,
    html: '<img src="/static/icons/fullscreen.svg" width="29" />',
    onClick: e => {
      if (!document.fullscreenElement) {
        // FIXME: the icon should also change when fullscreen
        // is already on when launching the viewer
        e.target.src = '/static/icons/fullscreen-exit.svg';
        document.documentElement.requestFullscreen()
      } else {
        // FIXME: the icon should also change when fullscreen
        // without clicking the button
        e.target.src = '/static/icons/fullscreen.svg';
        document.exitFullscreen()
      }
    }
  });
});

lightbox.on('closingAnimationStart', () => {
  document.body.classList.remove('sidebar-open');
});

const _deepZoomPlugin = new PhotoSwipeDeepZoom(lightbox, {
  // deep zoom plugin options, for example:
  tileSize: 254,
  tileOverlap: 1
});


lightbox.on('uiRegister', function () {
  lightbox.pswp.ui.registerElement({
    name: 'diapo-button',
    ariaLabel: 'Start slideshow',
    order: 16,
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

// lightbox.on('uiRegister', function() {
//   lightbox.pswp.ui.registerElement({
//     name: 'diapo-button',
//     ariaLabel: 'Start slideshow',
//     order: 17,
//     isButton: true,
//     html: '<img src="/static/icons/play.svg" width="32" />',
//     onClick: (event, el) => {
//       const pswp = lightbox.pswp;

//       // todo: ugly hack. make it stopable. make it once only
//       const next = () => {
//         pswp.next();

//         // pswp.currSlide.zoomTo(
//         //   0.5, // slide zoom level, 1 - original image size
//         //   { x: pswp.currSlide.pan, y: 0 }, // zoom center point
//         //   0, // transition duration, can be 0
//         //   false // wether pan/zoom bounds should be ignored
//         // );
//         const rl = pswp.currSlide.currZoomLevel;
//         pswp.currSlide.zoomTo(
//           1.5*rl, // slide zoom level, 1 - original image size
//           { x: pswp.currSlide.primaryImageWidth / 2, y: pswp.currSlide.primaryImageHeight / 2 }, // zoom center point
//           0, // transition duration, can be 0
//           false // wether pan/zoom bounds should be ignored
//         );
//         setTimeout(() =>
//         pswp.currSlide.zoomTo(
//           rl, // slide zoom level, 1 - original image size
//           { x: pswp.currSlide.primaryImageWidth / 2, y: pswp.currSlide.primaryImageHeight / 2 }, // zoom center point
//           5000, // transition duration, can be 0
//           false // wether pan/zoom bounds should be ignored
//         ), 500);

//         setTimeout(() => next(), 6000)
//       }
//       setTimeout(() => next(), 4000)
//     }
//   });
// });

window.lightbox = lightbox;

const evtSource = new WebSocket("ws://localhost:8080/api/album/01989A04-106C-7CD7-BE72-9BF7899C55C2/live-comments");

evtSource.onmessage = (event) => {
  console.log(event)
};
