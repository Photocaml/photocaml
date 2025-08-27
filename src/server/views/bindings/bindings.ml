open Brr

module DOM_token_list = struct
  type t = Jv.t

  let add t classes =
    let classes = Array.map ~f:Jv.of_string classes in
    Jv.call t "add" classes |> ignore

  let remove t classes =
    let classes = Array.map ~f:Jv.of_string classes in
    Jv.call t "remove" classes |> ignore
end

module El = struct
  include El

  let get_jv elt prop = Jv.get (El.to_jv elt) prop
  let get elt prop = get_jv elt prop |> El.of_jv
  let global_jv prop = Jv.get (Window.to_jv G.window) prop
  let template_content elt = get elt "content"
  let class_list elt : DOM_token_list.t = get_jv elt "classList"

  let user_data elt key =
    let open Option in
    let key = Printf.sprintf "data-%s" key in
    El.at (Jstr.v key) elt >|= Jstr.to_string

  let clone_node ?(deep = true) elt =
    Jv.call (El.to_jv elt) "cloneNode" [| Jv.of_bool deep |] |> El.of_jv

  let replace_children t children =
    Jv.call (El.to_jv t) "replaceChildren" children |> ignore

  let set_inner_html t html =
    El.set_prop (El.Prop.jstr (Jstr.v "innerHTML")) (Jstr.v html) t

  let select_one_exn ?root ~selector () =
    let msg = Printf.sprintf "No element with selector %S" selector in
    El.find_first_by_selector ?root (Jstr.v selector) |> Option.get_exn_or msg
end

module Uri = struct
  include Uri

  let set_fragment t fragment =
    let t = to_jv t in
    Jv.set t "hash" @@ Jv.of_string fragment
end

module Window = struct
  include Window

  let get_location t =
    let t = to_jv t in
    Jv.get t "location" |> Uri.of_jv
end

module Form_data = struct
  type t = Jv.t

  let make elt : t =
    let c = Jv.get Jv.global "FormData" in
    Jv.new' c [| Brr.El.to_jv elt |]

  let append t ~name value =
    Jv.call t "append" @@ Array.map ~f:Jv.of_string [| name; value |] |> ignore
end

module URL_search_params = struct
  type t = Jv.t

  let make (form_data : Form_data.t) : t =
    let c = Jv.get Jv.global "URLSearchParams" in
    Jv.new' c [| form_data |]
end

module Photoswipe = struct
  type t = Jv.t

  module Slide = struct
    type t = Jv.t

    module Data = struct
      type t = Jv.t

      let of_jv t = t

      let element t =
        let open Option in
        Jv.find t "element" >|= El.of_jv
    end

    module Content = struct
      type t = Jv.t

      let of_jv t = t
      let data t = Jv.get t "data" |> Data.of_jv

      let element t =
        let open Option in
        Jv.find t "element" >|= El.of_jv
    end
  end

  module Core = struct
    type t = Jv.t

    let close t = Jv.call t "close" [||] |> ignore
  end

  module Lightbox = struct
    type t = Jv.t

    let make options : t =
      let c = Jv.get Jv.global "PhotoSwipeLightbox" in
      Jv.new' c [| Brr.El.to_jv options |]

    let init t = Jv.call t "init" [||] |> ignore
    let pswp t : Core.t option = Jv.find t "pswp"
    let should_open t = Jv.get t "shouldOpen" |> Jv.to_bool

    module Event = struct
      type pointer = { type_ : string; original_event : Ev.Pointer.t Ev.t }

      let pointer_of_jv t : Ev.Pointer.t Ev.t =
        Jv.get t "originalEvent" |> Ev.of_jv

      let content_of_jv t : Slide.Content.t =
        Jv.get t "content" |> Slide.Content.of_jv

      type _ t =
        | Bind_events : unit t
            (** When photoswipe binds DOM events (such as pointer events, wheel,
                etc)*)
        | Before_open
        | Change
        | After_init
        | Close
        | Destroy : unit t
        | Content_activate : Slide.Content.t t
        | Opening_animation_end : unit t
        | Pointer_down : Ev.Pointer.t Ev.t t

      let event_name (type a) (event : a t) =
        match event with
        | Before_open -> "beforeOpen"
        | Bind_events -> "bindEvents"
        | Change -> "change"
        | After_init -> "afterInit"
        | Close -> "close"
        | Destroy -> "destroy"
        | Pointer_down -> "pointerDown"
        | Opening_animation_end -> "openingAnimationEnd"
        | Content_activate -> "contentActivate"
    end

    let on (type a) (event : a Event.t) ~(f : a -> unit) t =
      let unit_callback event f =
        Jv.call t "on" [| event; Jv.repr f |] |> ignore
      in
      let event_name = Jv.of_string (Event.event_name event) in
      match event with
      | Before_open | Bind_events | Change | After_init | Close | Destroy ->
          unit_callback event_name f
      | Pointer_down ->
          let f' pe = f @@ Event.pointer_of_jv pe in
          Jv.call t "on" [| event_name; Jv.repr f' |] |> ignore
      | Opening_animation_end -> unit_callback event_name f
      | Content_activate ->
          let f' pe = f @@ Event.content_of_jv pe in
          Jv.call t "on" [| event_name; Jv.repr f' |] |> ignore

    let off (type a) (event : a Event.t) ~(f : a -> unit) t =
      let name = Event.event_name event in
      let ev = Jv.of_string name in
      Jv.call t "off" [| ev; Jv.repr f |] |> ignore

    let load_and_open t idx gallery =
      let options = Jv.obj [| ("gallery", El.to_jv gallery) |] in
      let _ = Jv.call t "loadAndOpen" [| Jv.of_int idx; options |] in
      let waiter, resolve = Lwt.wait () in
      let event = Event.Opening_animation_end in
      let rec f () =
        Lwt.wakeup_later resolve ();
        off event ~f t
      in
      let () = on event ~f t in
      waiter
  end

  let current_slide t : Slide.t = Jv.get t "currSlide"
end
