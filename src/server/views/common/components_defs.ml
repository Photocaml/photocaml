open Components

let sort_select =
  let open Icons_dropdown in
  let default =
    {
      id = "sort-clock-ascending";
      icon = "sort-clock-ascending-outline";
      alt = "Sort by date ascending";
    }
  in
  {
    name = "sort";
    default;
    choices =
      default
      :: [
           {
             id = "sort-clock-descending";
             icon = "sort-clock-descending-outline";
             alt = "Sort by date descending";
           };
           { id = "shuffle"; icon = "shuffle-variant"; alt = "Shuffle sort" };
         ];
  }
