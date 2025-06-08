open Model

let of_list = Dream.to_path

let item_l (item : Image.t) variant =
  [
    "store";
    Utils.Uuid.to_string item.uuid;
    Files.Paths.Variant.to_string variant;
  ]

let item item variant = of_list (item_l item variant)
