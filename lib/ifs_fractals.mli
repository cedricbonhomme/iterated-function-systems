(** Fractals drawn by iterated function systems.

    An {i iterated function system} is a handful of affine maps of the
    plane, each contracting. Applied over and over to a point, in an
    order drawn at random, they trace out a single figure — the
    {i attractor} of the system — no matter where one starts. That
    procedure is the {i chaos game}, and it is all this library does: run
    it, and put the points it visits on a screen or in a file.

    {[
      Ifs_fractals.show Ifs_fractals.barnsley 200_000
    ]}

    Sixteen systems are predefined, from {!barnsley} to {!vegvisir}; more
    can be read from Fractint [.ifs] files with {!load_fractint}, or
    written by hand as an {!ifs} record. *)

(** {1 Systems in the plane} *)

(** A point of the plane — and, in an {!ifs}, the corner or the size of
    a viewport. *)
type point = { x : float; y : float }

(** One affine map, with the probability of choosing it.

    [kf] is [[|a; b; c; d; e; f|]], encoding
    [x' = a*x + b*y + c] and [y' = d*x + e*y + f].

    [pb] is a {e cumulative} threshold rather than a weight: each
    transform of a list carries the sum of its own probability and those
    before it, so that picking one is a single comparison against a
    random number. The last transform of a list must therefore have
    [pb = 1.0].

    Beware that a Fractint table writes the same six numbers in a
    different order; see {!parse_fractint}. *)
type transfo = { pb : float; kf : float array }

(** A system, and the part of the plane to show it in: the corner [po]
    and the size [sz] of the viewport, then the transforms [lt]. *)
type ifs = { po : point; sz : point; lt : transfo list }

(** {1 Systems in space} *)

(** A point of space. The fields carry a 3 so as not to shadow the flat
    ones. *)
type point3 = { x3 : float; y3 : float; z3 : float }

(** One affine map of space. [kf3] is twelve numbers,
    [[|a; b; c; d; e; f; g; h; i; j; k; l|]], encoding
    [x' = a*x + b*y + c*z + j], [y' = d*x + e*y + f*z + k] and
    [z' = g*x + h*y + i*z + l] — the matrix first and the translation
    last, which is the order a Fractint [(3D)] entry uses, unlike the
    flat {!transfo}. [pb3] is cumulative, as [pb] is. *)
type transfo3 = { pb3 : float; kf3 : float array }

(** A system in space. It carries no viewport: which part of space to
    show depends on the direction it is looked at from, so the region is
    worked out once the points have been projected, by {!fit3}. *)
type ifs3 = { lt3 : transfo3 list }

(** Either kind of system — what reading a file gives back. *)
type system = Flat of ifs | Solid of ifs3

(** Raised by the Fractint reader, and by the framing when a system has
    no attractor to frame. *)
exception Ifs_error of string

(** {1 The chaos game} *)

(** [image kf p] is the point [p] moved by the affine map [kf]. *)
val image : float array -> point -> point

(** [image3 kf3 p] is the same in space. *)
val image3 : float array -> point3 -> point3

(** [iterate fs n plot] plays the chaos game: starting from an arbitrary
    point, it applies [n] transforms of [fs], each drawn at random
    against the cumulative thresholds, and hands every point it visits
    to [plot]. The first few dozen points are the transient before the
    orbit settles onto the attractor; callers that care drop them. *)
val iterate : ifs -> int -> (point -> unit) -> unit

(** The chaos game in space. Its attractor cannot be drawn directly: the
    maps mix all three coordinates, so flattening {e them} would
    describe a different system altogether. Only the points are
    flattened, by {!project}. *)
val iterate3 : ifs3 -> int -> (point3 -> unit) -> unit

(** [project ?yaw ?pitch p] is the orthographic projection of [p]: turn
    it by [yaw] around the vertical axis, tip it by [pitch], and drop
    the depth. Both angles are in radians, and default to zero — where
    [x] and [y] are kept as they are and [z] is what disappears. *)
val project : ?yaw:float -> ?pitch:float -> point3 -> point

(** A system seen as a source of plane points, which is what the framing
    and the rendering below consume. [source fs] is just {!iterate}. *)
val source : ifs -> int -> (point -> unit) -> unit

(** A solid system seen the same way, its points projected as they come.
    *)
val source3 :
  ?yaw:float -> ?pitch:float -> ifs3 -> int -> (point -> unit) -> unit

(** [area kf] is the factor by which the map [kf] scales areas, the
    absolute value of its determinant. It is what weights a transform
    whose probability a file leaves out. *)
val area : float array -> float

(** [volume kf3] is the same for a map of space. *)
val volume : float array -> float

(** {1 Drawing on screen}

    These need a graphical display; everything under
    {!section-rendering} does not. *)

(** Whether the graphics window is open. This asks the graphics library
    rather than remembering, since the window may have been closed
    behind our back — by [Graphics.close_graph] or by the window
    manager. *)
val window_open : unit -> bool

(** Open the graphics window. [draw] does this by itself if needed; call
    it to choose another geometry than the default 400x640. *)
val init : ?geometry:string -> unit -> unit

(** [draw fs n] plays the chaos game [n] times into the graphics window,
    opening one if none is open, and returns with the window still up.
    Nothing then reads events, so the window manager's close button will
    not answer: at a prompt, prefer {!show}. *)
val draw : ifs -> int -> unit

(** [show fs n] draws, waits for a keypress, and closes the window. *)
val show : ifs -> int -> unit

(** [draw_system ?yaw ?pitch sys n] draws either kind of system, a solid
    one framed for the requested view. *)
val draw_system : ?yaw:float -> ?pitch:float -> system -> int -> unit

(** {!show} for either kind of system. *)
val show_system : ?yaw:float -> ?pitch:float -> system -> int -> unit

(** {1:rendering Rendering to a file}

    No display is involved here, and no image library: the PNG writer is
    a few dozen lines of the standard library. *)

(** [render ?width ?height fs n] plays the chaos game into an off-screen
    array of [width * height] hit counts — how often each pixel was
    visited — with row 0 at the top. Both default to the size of the
    graphics window, 400 by 640. *)
val render : ?width:int -> ?height:int -> ifs -> int -> int array

(** [save_png ?width ?height ?color fs n file] renders [fs] and writes
    it as an 8-bit PNG. By default the image is black points on white,
    like a screenshot of the graphics window; with [~color:true] each
    pixel is instead colored by how often the chaos game visited it, on
    a log scale from light to dark, which reveals the density structure
    of the attractor. *)
val save_png :
  ?width:int -> ?height:int -> ?color:bool -> ifs -> int -> string -> unit

(** {!save_png} for either kind of system. *)
val save_png_system :
  ?width:int -> ?height:int -> ?color:bool -> ?yaw:float -> ?pitch:float ->
  system -> int -> string -> unit

(** The colors a density rendering ramps through, light to dark on the
    white background (the YlGnBu sequential palette). *)
val density_ramp : (int * int * int) array

(** The CRC-32 of a string, as the PNG format computes it over a chunk.
    *)
val crc32 : string -> int

(** The Adler-32 of a string, as the zlib stream inside a PNG ends with.
    *)
val adler32 : string -> int

(** {1 Framing an attractor}

    Neither a Fractint file nor a solid system says which part of the
    plane to show, so the chaos game is run once to find where the
    attractor lands. The first points are dropped, being the transient,
    and [aspect] — the width over height of the target image — is
    matched so the picture is not distorted. *)

(** [fit fs] is [fs] with a viewport around its attractor.
    @raise Ifs_error if the transforms have no attractor to frame,
    because the points escape to infinity. *)
val fit : ?samples:int -> ?margin:float -> ?aspect:float -> ifs -> ifs

(** [fit3 fs] is the corner and the size of a viewport around a solid
    system seen from the given direction — a viewport per view, since
    an [ifs3] stores none.
    @raise Ifs_error as {!fit} does. *)
val fit3 :
  ?samples:int -> ?margin:float -> ?aspect:float -> ?yaw:float ->
  ?pitch:float -> ifs3 -> point * point

(** {1 Reading Fractint files}

    A [.ifs] file holds one or more named systems, one transform per
    line between braces, as six or seven numbers separated by spaces,
    tabs or commas, with [;] starting a comment:

    {[
      fern {                          ; Barnsley's Black Spleenwort
        0    0    0    .16 0 0    .01
        .85  .04 -.04  .85 0 1.6  .85
      }
    ]}

    [example/classics.ifs], in the source distribution, collects a dozen
    such systems. *)

(** Read every system a Fractint file holds, by name.

    A row of the file reads [a b c d e f], meaning [x' = a*x + b*y + e]
    and [y' = c*x + d*y + f] — {e not} the order of {!transfo}, which is
    why copying numbers out of a Fractint table by hand is a good way to
    draw an empty window. The seventh number, if there is one, is a
    plain weight rather than a cumulative threshold, and is converted;
    when a file gives no weights at all, each transform is weighted by
    its {!area}, which is what makes the chaos game fill the attractor
    evenly.

    An entry whose rows are twelve numbers or more is a system in space,
    which Fractint marks by writing [(3D)] after its name; the marker is
    dropped from the name returned here. Mixing the two arities in one
    entry is an error.

    The format records no viewport, so a flat system is framed by {!fit}
    as it is read — hence [samples], [margin] and [aspect].

    @raise Ifs_error on a malformed file. *)
val parse_fractint :
  ?samples:int -> ?margin:float -> ?aspect:float -> string ->
  (string * system) list

(** {!parse_fractint} applied to the contents of a file. *)
val load_fractint :
  ?samples:int -> ?margin:float -> ?aspect:float -> string ->
  (string * system) list

(** {1 The predefined fractals} *)

(** Barnsley's fern, the Black Spleenwort. *)
val barnsley : ifs

(** The Sierpiński triangle, on the corners (0,0), (2,0) and (1, √3). *)
val sierpinski : ifs

(** A dragon curve. *)
val dragon : ifs

(** A coral-like branching shape. *)
val coral : ifs

(** A fractal tree. *)
val tree : ifs

(** A star-shaped spiral. *)
val star : ifs

(** A zigzag pattern. *)
val zigzag : ifs

(** A crystal-like shape. *)
val crystal : ifs

(** A binary branching pattern. *)
val binary : ifs

(** A spiral galaxy. *)
val galaxy : ifs

(** One side of the Koch snowflake: the curve from (0,0) to (1,0). *)
val koch : ifs

(** A maple leaf. *)
val maple : ifs

(** The coiled tip of a young fern frond, a spiral made of spirals. *)
val fiddlehead : ifs

(** A flower head built on phyllotaxis: buds placed by the golden
    angle, each bud a miniature rosette of rosettes. *)
val sunflower : ifs

(** Queen Anne's lace, the wild carrot: an umbel of umbels, where every
    flower cluster on the dome is a whole miniature of the plant. *)
val lace : ifs

(** An eight-armed rune star, after the Icelandic vegvísir stave. *)
val vegvisir : ifs

(** Every predefined fractal: its name, the system, and a number of
    iterations that draws it well. *)
val all : (string * ifs * int) list
