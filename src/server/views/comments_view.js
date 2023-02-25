import EasyMDE from 'easymde';
import 'easymde/dist/easymde.min.css'; /* TODO DO IT MYSELF */
import 'bulma/css/bulma.min.css';


/*

import {basicSetup, EditorView} from "codemirror"
import {markdown} from "@codemirror/lang-markdown"
import {languages} from "@codemirror/language-data"

// The Markdown parser will dynamically load parsers
// for code blocks, using @codemirror/language-data to
// look up the appropriate dynamic import.
let view = new EditorView({
  doc: "Hello\n\n```javascript\nlet x = 'y'\n```",
  extensions: [
    basicSetup,
    markdown({codeLanguages: languages})
  ],
  parent: document.body
})*/

var _editor = new EasyMDE({
    element: document.getElementById("f_body"),
    toolbar: false,
    spellChecker: false,
    maxHeight: "5rem",
    status: false,
    forceSync: true,
    placeholder: "Commentaire honnête et constructif..." });

const post_comment = (item_key) => {
  const url = "/api/comment/post"

  var data = new FormData(document.getElementById('f_comment_post'));
  data.append('f_image_key', item_key);
  console.log (item_key);


  fetch(url, {
    method : "POST",
    headers: {
      'Content-Type': 'application/x-www-form-urlencoded',
    },
    body: new URLSearchParams(data),
  }).then(
      response => response.text() // .json(), etc.
  ).then(
      html => console.log(html)
  );
}

var submit = document.getElementById('f_submit');
submit.addEventListener('click', (elt, ev) =>
  post_comment(document.body.dataset.itemKey))

var fetch_comments = () => {
  const url = '/api/comments/' + document.body.dataset.itemKey
  console.log(url)
  fetch(url, { method : "GET" })
  .then(
      response => response.text() // .json(), etc.
  ).then(
      html => console.log(html)
  );
}


fetch_comments ()
