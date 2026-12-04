;;; anthe-windows.el --- Resize windows from a repeating key map -*- lexical-binding: t; -*-
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  `SPC w .' enters a resize mode: h/j/k/l move the window border in that
;;  direction, and any key outside the mode leaves it.
;;
;;  Tiled EXWM windows live in Emacs windows, so the same commands resize
;;  them.  Floating EXWM windows are resized directly instead.  The mode uses
;;  `set-transient-map', whose map EXWM checks before sending a key to the
;;  application, so it also works from an EXWM buffer.
;;
;;; Code:

(require 'color)

;; Without these, windows snap to whole character cells
(setq window-resize-pixelwise t
      frame-resize-pixelwise t)

(defvar anthe/window-resize-step '(5 . 2)
  "Columns and lines moved by one resize step.")

(defun anthe/window--move-border (direction steps)
  "Move the border of the selected window STEPS steps in DIRECTION.
The right or bottom border is moved when there is a window beyond it,
otherwise the left or top one, so the border follows the key."
  (let* ((horizontal (memq direction '(left right)))
         (delta (* steps (if horizontal
                             (car anthe/window-resize-step)
                           (cdr anthe/window-resize-step))))
         (delta (if (memq direction '(left up)) (- delta) delta)))
    (cond
     ((and (derived-mode-p 'exwm-mode) (bound-and-true-p exwm--floating-frame))
      (let ((pixels (* delta (if horizontal (frame-char-width) (frame-char-height)))))
        (if horizontal
            (exwm-layout-enlarge-window-horizontally pixels)
          (exwm-layout-enlarge-window pixels))))
     ((window-in-direction (if horizontal 'right 'below))
      (enlarge-window delta horizontal))
     ((window-in-direction (if horizontal 'left 'above))
      (enlarge-window (- delta) horizontal)))))

(defmacro anthe/window--define-move (name direction steps)
  "Define NAME, moving the window border STEPS steps in DIRECTION."
  `(defun ,name ()
     ,(format "Move the window border %s by %d step(s)." direction steps)
     (interactive)
     (anthe/window--move-border ',direction ,steps)))

(anthe/window--define-move anthe/window-border-left left 1)
(anthe/window--define-move anthe/window-border-down down 1)
(anthe/window--define-move anthe/window-border-up up 1)
(anthe/window--define-move anthe/window-border-right right 1)
(anthe/window--define-move anthe/window-border-left-more left 3)
(anthe/window--define-move anthe/window-border-down-more down 3)
(anthe/window--define-move anthe/window-border-up-more up 3)
(anthe/window--define-move anthe/window-border-right-more right 3)

(defun anthe/window-resize-quit ()
  "Leave the window resize mode."
  (interactive))

(defvar-keymap anthe/window-resize-map
  "h" #'anthe/window-border-left
  "j" #'anthe/window-border-down
  "k" #'anthe/window-border-up
  "l" #'anthe/window-border-right
  "H" #'anthe/window-border-left-more
  "J" #'anthe/window-border-down-more
  "K" #'anthe/window-border-up-more
  "L" #'anthe/window-border-right-more
  "=" #'balance-windows
  "m" #'doom/window-maximize-buffer
  "u" #'winner-undo
  "<escape>" #'anthe/window-resize-quit
  "q" #'anthe/window-resize-quit)

(defun anthe/window-resize ()
  "Resize windows with single keys until another key is pressed."
  (interactive)
  (set-transient-map
   anthe/window-resize-map
   ;; Checked before each command: stay for the keys of the map, except quit
   (lambda ()
     (and (eq this-command (lookup-key anthe/window-resize-map (this-command-keys-vector)))
          (not (eq this-command #'anthe/window-resize-quit))))
   nil
   "Resize: hjkl move border, HJKL more, = balance, m maximize, u undo, ESC quit"))

(map! :leader
      :desc "Resize windows" "w ." #'anthe/window-resize)

;;; Gaps between the windows

;; Gaps between the windows, and margins: left and right of the windows,
;; between them and the top bar, and the echo area, under which too.  The top
;; bar and the echo area run the frame's whole width.  Under EXWM the gaps
;; are holes cut in the frame (its X shape): the wallpaper shows there as it
;; is, neither tinted nor blurred, and the applications' rounded corners
;; round into it; the child frames (completion popups) are kept whole across
;; them.  The window dividers make the gaps between windows, the outer
;; fringes the margins beside them, the room under the top bar's text the
;; margin under it; the margin above the echo area is taken from the
;; dividers under the bottom windows.
(defvar anthe/window-gap 8
  "Pixels between two windows.")

(defvar anthe/window-margin 8
  "Pixels left and right of the windows, by the frame's edges.")

(defvar anthe/window-bar-gap nil
  "Pixels between the top bar and the windows; nil: `anthe/window-margin'.")

(defvar anthe/window-bar-padding 0
  "Pixels of the top bar above and under its text.")

(defvar anthe/window-echo-gap nil
  "Pixels between the windows and the echo area, at most `anthe/window-gap';
nil: `anthe/window-margin'.")

(defvar anthe/window-echo-margin 0
  "Pixels under the echo area, by the frame's bottom edge.")

(defvar anthe/window-radius 7
  "Pixels of the windows' rounded corners, 0 for square ones.
The corners are cut in steps of a pixel, not smoothed as picom's.")

(defvar anthe/window-child-radius 6
  "Pixels of the child frames' rounded corners (completion popups), 0 for
square ones.")

(defvar-local anthe/window-cards-function nil
  "When non-nil, a function of a window showing this buffer giving the cards
kept of it, each (LEFT TOP RIGHT BOTTOM) in its frame's pixels: the rest of
the window is cut out, the wallpaper showing there.")

(defun anthe/window-cards (window property)
  "The cards in WINDOW: the text of each value of PROPERTY, from the first
to the last character of its lines, bar the space aligning them, as many of
its lines as show.  For `anthe/window-cards-function'.
Measured again only when the text, the scrolling, the size or the font
changed: measuring lays out the window from its top for each line."
  (with-current-buffer (window-buffer window)
    (let ((key (list (current-buffer) property (buffer-modified-tick)
                     (window-start window) (window-end window)
                     (window-hscroll window) (window-body-pixel-edges window)
                     (default-font-width) (default-font-height)))
          (cache (window-parameter window 'anthe/window-cards)))
      (if (equal key (car cache))
          (cdr cache)
        (let ((cards (anthe/window-cards--measure window property)))
          (set-window-parameter window 'anthe/window-cards (cons key cards))
          cards)))))

(defun anthe/window-cards--measure (window property)
  "The cards in WINDOW, measured: see `anthe/window-cards'."
  (with-current-buffer (window-buffer window)
    (pcase-let ((`(,body-left ,body-top ,body-right ,body-bottom) (window-body-pixel-edges window))
                (cards nil)
                (pos (window-start window))
                (end (min (point-max) (or (window-end window t) (point-max)))))
      (save-excursion
        (while (< pos end)
          (let ((name (get-text-property pos property))
                ;; A card's text is a line's part at most
                (next (min (next-single-property-change pos property nil end)
                           (progn (goto-char pos) (line-end-position)))))
            (when name
              (let ((from pos))
                ;; The space reaching the card's column is not the card
                (while (and (< from next)
                            (eq (car-safe (get-text-property from 'display)) 'space))
                  (setq from (1+ from)))
                (when-let* (((< from next))
                            (left (pos-visible-in-window-p from window t))
                            ;; The last character, and its width: an aligning
                            ;; space after it is placed oddly on a line cut
                            ;; by the window's bottom
                            (last (pos-visible-in-window-p (1- next) window t))
                            (right (list (+ (car last)
                                            (string-pixel-width (buffer-substring (1- next) next))))))
                  (let* ((height (or (nth 4 left)
                                     (cdr (window-text-pixel-size
                                           window (line-beginning-position) (line-end-position)))))
                         (x1 (+ body-left (car left)))
                         (x2 (+ body-left (car right)))
                         (y1 (+ body-top (max 0 (cadr left))))
                         (y2 (+ body-top (cadr left) height))
                         (card (assq name cards)))
                    (if card
                        (setcdr card (list (min x1 (nth 1 card)) (min y1 (nth 2 card))
                                           (max x2 (nth 3 card)) (max y2 (nth 4 card))))
                      (push (list name x1 y1 x2 y2) cards))))))
            (setq pos (if (= next pos) (1+ pos) next))))
        (mapcar (pcase-lambda (`(,_ ,x1 ,y1 ,x2 ,y2))
                  (list x1 y1 (min x2 body-right) (min y2 body-bottom)))
                cards)))))

(defun anthe/window-gaps--bar-gap ()
  (or anthe/window-bar-gap anthe/window-margin))

(defun anthe/window-gaps--echo-gap ()
  (min anthe/window-gap (or anthe/window-echo-gap anthe/window-margin)))

(defun anthe/window-gaps--colours (&rest _)
  "Colour the dividers as the background, where they are not cut out."
  (when anthe/window-gaps-mode
    (let ((background (face-attribute 'default :background nil t)))
      (dolist (face '(window-divider window-divider-first-pixel window-divider-last-pixel))
        (set-face-attribute face nil :foreground background)))))

(defun anthe/window-gaps--bar-room ()
  "A tab bar item, empty, giving the bar room above and under its text."
  (when-let* ((anthe/window-gaps-mode)
              (info (font-info (face-font 'tab-bar))))
    (let* ((ascent (+ (aref info 8) anthe/window-bar-padding))
           (height (+ ascent (aref info 9) anthe/window-bar-padding
                      (anthe/window-gaps--bar-gap))))
      `((anthe-window-gaps menu-item
         ,(propertize " " 'display `(space :width (0) :height (,height)
                                     :ascent ,(round (* 100.0 ascent) height)))
         ignore)))))

(defun anthe/window-gaps--frames ()
  "The frames shaped: EXWM's workspaces."
  (and (bound-and-true-p exwm--connection) (bound-and-true-p exwm-workspace--list)
       (seq-filter #'frame-live-p exwm-workspace--list)))

;; The mode line's right end before the right fringe, off the margin cut
;; there (doom-modeline follows it too)
(setq mode-line-right-align-edge 'right-fringe)

(defun anthe/window-gaps--margins (window)
  "The margins beside WINDOW, (LEFT . RIGHT): by the frame's edges."
  (if anthe/window-gaps-mode
      (cons (if (window-at-side-p window 'left) anthe/window-margin 0)
            (if (window-at-side-p window 'right) anthe/window-margin 0))
    '(0 . 0)))

(defun anthe/window-gaps--fringes (frame)
  "Widen the fringes of FRAME's windows by the frame's edges by the margin:
the buffer's, else the frame's, and the margin."
  (dolist (window (window-list frame 'never))
    (let* ((buffer (window-buffer window))
           (margins (anthe/window-gaps--margins window))
           (left (+ (or (buffer-local-value 'left-fringe-width buffer)
                        (frame-parameter frame 'left-fringe) 8)
                    (car margins)))
           (right (+ (or (buffer-local-value 'right-fringe-width buffer)
                         (frame-parameter frame 'right-fringe) 8)
                     (cdr margins))))
      (unless (equal (take 2 (window-fringes window)) (list left right))
        (set-window-fringes window left right nil t)))))

(defun anthe/window-gaps--round (left top right bottom radius)
  "The rectangle LEFT TOP RIGHT BOTTOM, its corners rounded by RADIUS pixels:
the middle, then a row of a pixel a step of the corners, each (LEFT TOP
RIGHT BOTTOM)."
  (let ((radius (min radius (/ (- right left) 2) (/ (- bottom top) 2))))
    (cons (list left (+ top radius) right (- bottom radius))
          (mapcan (lambda (row)
                    (let* ((dy (- radius row 0.5))
                           (inset (round (- radius (sqrt (- (* radius radius) (* dy dy)))))))
                      (list (list (+ left inset) (+ top row) (- right inset) (+ top row 1))
                            (list (+ left inset) (- bottom row 1) (- right inset) (- bottom row)))))
                  (number-sequence 0 (1- radius))))))

(defun anthe/window-gaps--rectangles (frame)
  "The rectangles of FRAME to keep: the top bar but the gap under it, the
windows but their dividers and margins, the echo area but its margin, and
the child frames."
  (let ((rects nil)
        (width (frame-native-width frame))
        (bar (tab-bar-height frame t))
        (mini (minibuffer-window frame)))
    (cl-labels ((add (left top right bottom)
                  (when (and (> right left) (> bottom top))
                    (push (make-instance 'xcb:RECTANGLE :x left :y top
                                         :width (- right left) :height (- bottom top))
                          rects)))
                (add-rounded (left top right bottom)
                  (dolist (rect (anthe/window-gaps--round left top right bottom
                                                          anthe/window-radius))
                    (apply #'add rect))))
      (when (> bar 0)
        (add 0 0 width (- bar (anthe/window-gaps--bar-gap))))
      (dolist (window (window-list frame 'never))
        (pcase-let ((`(,left ,top ,right ,bottom) (window-pixel-edges window))
                    (`(,margin-left . ,margin-right) (anthe/window-gaps--margins window)))
          (if-let* ((cards (buffer-local-value 'anthe/window-cards-function
                                               (window-buffer window))))
              ;; A buffer of cards (the dashboard, the wallpaper): only them
              (dolist (card (funcall cards window))
                (apply #'add-rounded card))
            (add-rounded (+ left margin-left) top
                         (- right (window-right-divider-width window) margin-right)
                         (- bottom (window-bottom-divider-width window))))
          ;; Above the echo area, the divider under the gap is kept
          (when (and (eq (window-frame mini) frame) (window-at-side-p window 'bottom)
                     (not (buffer-local-value 'anthe/window-cards-function
                                              (window-buffer window))))
            (add left (+ (- bottom (window-bottom-divider-width window))
                         (anthe/window-gaps--echo-gap))
                 right bottom))))
      (when (eq (window-frame mini) frame)
        (pcase-let ((`(,left ,top ,right ,bottom) (window-pixel-edges mini)))
          (add left top right (- bottom anthe/window-echo-margin))))
      (dolist (child (frame-list))
        (when (and (eq (frame-parameter child 'parent-frame) frame)
                   (frame-visible-p child))
          (pcase-let ((`(,x . ,y) (frame-position child))
                      (`(,left ,top ,right ,bottom) (frame-edges child 'outer-edges)))
            (add x y (+ x (- right left)) (+ y (- bottom top)))))))
    rects))

(defun anthe/window-gaps--signature (rectangles)
  "RECTANGLES as numbers, to compare."
  (mapcar (lambda (r) (list (slot-value r 'x) (slot-value r 'y)
                            (slot-value r 'width) (slot-value r 'height)))
          rectangles))

;; The echo area back to one line once its text is gone: Doom's grow-only
;; kept it as tall as its longest message, empty, behind the windows' gap,
;; until C-g
(setq resize-mini-windows t)

;; Vertico's overlays (the count and the candidates of a buffer switch) were
;; left in a minibuffer no longer in use.  Emacs measures them to size the
;; echo area at each change of frame (a monitor, a timer drawing the other
;; one's dashboard): it grew to as many empty lines as they had, a moment.
;; Taken away once no minibuffer is left.
(defun anthe/minibuffer-clean ()
  "Delete the overlays left in the minibuffers, when none is in use."
  (when (zerop (minibuffer-depth))
    (dolist (buffer (buffer-list))
      (when (and (minibufferp buffer) (buffer-live-p buffer))
        (with-current-buffer buffer
          (delete-all-overlays))))))

(add-hook 'minibuffer-exit-hook
          (lambda () (run-at-time 0 nil #'anthe/minibuffer-clean)))

(defvar anthe/window-gaps--shape-ready nil)

(defun anthe/window-gaps--shape (frame)
  "Cut the gaps out of FRAME's EXWM container, or fill them back."
  (unless anthe/window-gaps--shape-ready
    (require 'xcb-shape)
    (xcb:get-extension-data exwm--connection 'xcb:shape)
    (setq anthe/window-gaps--shape-ready t))
  (let* ((container (frame-parameter frame 'exwm-container))
         (rectangles (and container anthe/window-gaps-mode (anthe/window-gaps--rectangles frame)))
         (shape (if anthe/window-gaps-mode (anthe/window-gaps--signature rectangles) 'none)))
    ;; Not sent again when the same (a shell's output scrolling)
    (when (and container (not (equal shape (frame-parameter frame 'anthe/window-gaps-shape))))
      (set-frame-parameter frame 'anthe/window-gaps-shape shape)
      (xcb:+request exwm--connection
        (if anthe/window-gaps-mode
            (make-instance 'xcb:shape:Rectangles
                           :operation xcb:shape:SO:Set
                           :destination-kind xcb:shape:SK:Bounding
                           :ordering xcb:ClipOrdering:Unsorted
                           :destination-window container
                           :x-offset 0 :y-offset 0
                           :rectangles rectangles)
          (make-instance 'xcb:shape:Mask
                         :operation xcb:shape:SO:Set
                         :destination-kind xcb:shape:SK:Bounding
                         :destination-window container
                         :x-offset 0 :y-offset 0
                         :source-bitmap xcb:Pixmap:None))))))

(defun anthe/window-gaps--round-children (frame)
  "Round the corners of FRAME's visible child frames, the completion popups."
  (dolist (child (frame-list))
    (when (and (eq (frame-parameter child 'parent-frame) frame)
               (frame-visible-p child))
      (pcase-let ((`(,left ,top ,right ,bottom) (frame-edges child 'outer-edges)))
        (xcb:+request exwm--connection
            (make-instance 'xcb:shape:Rectangles
                           :operation xcb:shape:SO:Set
                           :destination-kind xcb:shape:SK:Bounding
                           :ordering xcb:ClipOrdering:Unsorted
                           :destination-window
                           (string-to-number (frame-parameter child 'outer-window-id))
                           :x-offset 0 :y-offset 0
                           :rectangles
                           (mapcar (pcase-lambda (`(,x1 ,y1 ,x2 ,y2))
                                     (make-instance 'xcb:RECTANGLE :x x1 :y y1
                                                    :width (- x2 x1) :height (- y2 y1)))
                                   (anthe/window-gaps--round
                                    0 0 (- right left) (- bottom top)
                                    (if anthe/window-gaps-mode anthe/window-child-radius 0)))))))))

(defvar anthe/window-gaps--timer nil)

(defun anthe/window-gaps--refresh ()
  "Set the margins and shape the frames again, now."
  (setq anthe/window-gaps--timer nil)
  (when-let* ((frames (anthe/window-gaps--frames)))
    (mapc #'anthe/window-gaps--fringes frames)
    (mapc #'anthe/window-gaps--shape frames)
    (mapc #'anthe/window-gaps--round-children frames)
    (xcb:flush exwm--connection))
  (anthe/window-edge--draw))

(defun anthe/window-gaps--update (&rest _)
  "Shape the frames again, once the changes of this command are done."
  (unless (timerp anthe/window-gaps--timer)
    (setq anthe/window-gaps--timer (run-at-time 0 nil #'anthe/window-gaps--refresh))))

(defun anthe/window-gaps--child-a (frame &rest _)
  "Shape again when FRAME, a child frame, shows, hides or moves."
  (when (and (framep frame) (frame-parameter frame 'parent-frame))
    (anthe/window-gaps--update)))

(define-minor-mode anthe/window-gaps-mode
  "Gaps between the windows and margins around them, the wallpaper showing
through.  After changing their sizes, call this again to apply them."
  :global t
  (let ((width (if anthe/window-gaps-mode anthe/window-gap 1)))
    (setq window-divider-default-right-width width
          window-divider-default-bottom-width width)
    (when window-divider-mode
      (window-divider-mode 1)))
  (let ((hook (if anthe/window-gaps-mode #'add-hook #'remove-hook)))
    (funcall hook 'doom-load-theme-hook #'anthe/window-gaps--colours)
    (funcall hook 'window-size-change-functions #'anthe/window-gaps--update)
    (funcall hook 'window-configuration-change-hook #'anthe/window-gaps--update)
    ;; The cards move with a scroll
    (funcall hook 'window-scroll-functions #'anthe/window-gaps--update))
  (dolist (fn '(make-frame-visible make-frame-invisible set-frame-position set-frame-size))
    (if anthe/window-gaps-mode
        (advice-add fn :after #'anthe/window-gaps--child-a)
      (advice-remove fn #'anthe/window-gaps--child-a)))
  ;; The room under the top bar's text, last of the bar
  (setq tab-bar-format (delq 'anthe/window-gaps--bar-room tab-bar-format))
  (when anthe/window-gaps-mode
    (setq tab-bar-format (append tab-bar-format '(anthe/window-gaps--bar-room))))
  (force-mode-line-update t)
  (if anthe/window-gaps-mode
      (anthe/window-gaps--colours)
    (dolist (face '(window-divider window-divider-first-pixel window-divider-last-pixel))
      (custom-theme-recalc-face face)))
  (anthe/window-gaps--refresh))

(when (display-graphic-p)
  ;; Once the top bar's items are set (anthe-bar.el)
  (add-hook 'emacs-startup-hook (lambda () (anthe/window-gaps-mode 1)) 90))

(map! :leader :desc "Gaps between windows" "t G" #'anthe/window-gaps-mode)

;;; An edge around the selected window, to see where the cursor is among
;;; several: a fine ring in the gap around it, rounded as the window, and a
;;; faint glow around the ring, as a neon's.  X windows of their own (the
;;; gaps are holes in the frame), shaped as rings, just above the frame (the
;;; applications' windows over them), letting the clicks through.  With two
;;; windows or more on the frame, the gaps on.

(defvar anthe/window-edge-width 2
  "Pixels of the edge around the selected window.")

(defvar anthe/window-edge-colour nil
  "The edge's colour, as \"#C792EA\"; nil: the top bar's current workspace's,
the theme's purple in Night Owl.  To change it, in config-local.el for
instance: (setq anthe/window-edge-colour \"#7FDBCA\").")

(defvar anthe/window-edge-glow '(3 . 0.35)
  "The glow around the edge, (PIXELS . OPACITY) from 0 to 1; nil: none.")

(defvar anthe/window-edge-glide nil
  "Non-nil: the edge glides to the window selected (picom's animation of a
window moved); nil: it shows there at once, made anew.")

(defvar anthe/window-edge--layers nil
  "The edge's X windows: an alist (LAYER ID . GEOMETRY), LAYER `edge' or
`glow', GEOMETRY (X Y WIDTH HEIGHT) last set.")

(defvar anthe/window-edge--last nil
  "The window last selected, but the minibuffer's.")

(defun anthe/window-edge--pixel ()
  "The edge's colour as an X pixel, 0xRRGGBB."
  (pcase-let ((`(,r ,g ,b) (color-values (or anthe/window-edge-colour
                                              (face-background 'anthe-bar-current-workspace nil t)
                                              (face-background 'cursor nil t)))))
    (logior (ash (ash r -8) 16) (ash (ash g -8) 8) (ash b -8))))

(defun anthe/window-edge--create (layer)
  "A new X window for LAYER: of the edge's colour, see-through to the clicks,
named for picom (rcfiles/picom/picom.conf), the glow faint."
  (let ((id (xcb:generate-id exwm--connection))
        (class (if anthe/window-edge-glide "anthe-window-edge-glide" "anthe-window-edge")))
    (xcb:+request exwm--connection
        (make-instance 'xcb:CreateWindow
                       :depth 0 :wid id :parent exwm--root
                       :x 0 :y 0 :width 1 :height 1 :border-width 0
                       :class xcb:WindowClass:InputOutput :visual 0
                       :value-mask (logior xcb:CW:BackPixel xcb:CW:OverrideRedirect)
                       :background-pixel (anthe/window-edge--pixel)
                       :override-redirect 1))
    (xcb:+request exwm--connection
        (make-instance 'xcb:icccm:set-WM_CLASS :window id :instance-name class :class-name class))
    (when (eq layer 'glow)
      ;; Its opacity, for picom
      (xcb:+request exwm--connection
          (make-instance 'xcb:ChangeProperty
                         :mode xcb:PropMode:Replace :window id
                         :property (exwm--intern-atom "_NET_WM_WINDOW_OPACITY")
                         :type xcb:Atom:CARDINAL :format 32 :data-len 1
                         :data (funcall (if xcb:lsb #'xcb:-pack-u4-lsb #'xcb:-pack-u4)
                                        (round (* (cdr anthe/window-edge-glow) #xffffffff))))))
    ;; No input: the clicks go to what is under
    (xcb:+request exwm--connection
        (make-instance 'xcb:shape:Rectangles
                       :operation xcb:shape:SO:Set :destination-kind xcb:shape:SK:Input
                       :ordering xcb:ClipOrdering:Unsorted
                       :destination-window id :x-offset 0 :y-offset 0 :rectangles nil))
    id))

(defun anthe/window-edge--destroy (&optional layer)
  "Do away with LAYER's X window, every layer's if nil."
  (dolist (entry anthe/window-edge--layers)
    (when (or (null layer) (eq (car entry) layer))
      (xcb:+request exwm--connection (make-instance 'xcb:DestroyWindow :window (cadr entry)))))
  (setq anthe/window-edge--layers
        (and layer (assq-delete-all layer anthe/window-edge--layers))))

(defun anthe/window-edge--window ()
  "The window to edge, nil for none: the selected one, or the one left for
the minibuffer; with two windows or more on the frame."
  (let* ((frame (selected-frame))
         (window (if (window-minibuffer-p) anthe/window-edge--last (selected-window))))
    (and anthe/window-gaps-mode
         (memq frame (anthe/window-gaps--frames))
         (window-live-p window)
         (eq (window-frame window) frame)
         (>= (length (window-list frame 'nomini)) 2)
         window)))

(defun anthe/window-edge--shape (id operation rects)
  (xcb:+request exwm--connection
      (make-instance 'xcb:shape:Rectangles
                     :operation operation :destination-kind xcb:shape:SK:Bounding
                     :ordering xcb:ClipOrdering:Unsorted
                     :destination-window id :x-offset 0 :y-offset 0
                     :rectangles (mapcar (pcase-lambda (`(,x1 ,y1 ,x2 ,y2))
                                           (make-instance 'xcb:RECTANGLE :x x1 :y y1
                                                          :width (- x2 x1) :height (- y2 y1)))
                                         rects))))

(defun anthe/window-edge--ring (layer frame rect inner outer)
  "Show LAYER as a ring around RECT (X1 Y1 X2 Y2, in FRAME's pixels), from
INNER to OUTER pixels out of it, rounded as the windows."
  (pcase-let* ((`(,frame-x ,frame-y . ,_) (frame-edges frame 'native-edges))
               (`(,x1 ,y1 ,x2 ,y2) rect)
               (width (+ (- x2 x1) (* 2 outer)))
               (height (+ (- y2 y1) (* 2 outer)))
               (geometry (list (+ frame-x x1 (- outer)) (+ frame-y y1 (- outer)) width height))
               (entry (assq layer anthe/window-edge--layers)))
    ;; picom glides a window moved, whatever its rules say: a new one in the
    ;; new place shows there at once
    (when (and entry (not anthe/window-edge-glide) (not (equal geometry (cddr entry))))
      (anthe/window-edge--destroy layer)
      (setq entry nil))
    (unless entry
      (setq entry (cons layer (cons (anthe/window-edge--create layer) nil)))
      (push entry anthe/window-edge--layers))
    (let ((id (cadr entry))
          (moved (not (equal geometry (cddr entry)))))
      (setcdr (cdr entry) geometry)
      ;; Kept above its frame; its shape made again only when it moved (a
      ;; ring shaped anew is a full rectangle a moment: it flashed while a
      ;; shell's output scrolled, each scroll drawing again)
      (xcb:+request exwm--connection
          (make-instance 'xcb:ConfigureWindow
                         :window id
                         :value-mask (logior xcb:ConfigWindow:X xcb:ConfigWindow:Y
                                             xcb:ConfigWindow:Width xcb:ConfigWindow:Height
                                             xcb:ConfigWindow:Sibling xcb:ConfigWindow:StackMode)
                         :x (nth 0 geometry) :y (nth 1 geometry) :width width :height height
                         :sibling (frame-parameter frame 'exwm-container)
                         :stack-mode xcb:StackMode:Above))
      (when moved
        (anthe/window-edge--shape id xcb:shape:SO:Set
                                  (anthe/window-gaps--round 0 0 width height
                                                            (+ anthe/window-radius outer)))
        (anthe/window-edge--shape id xcb:shape:SO:Subtract
                                  (anthe/window-gaps--round (- outer inner) (- outer inner)
                                                            (- width (- outer inner))
                                                            (- height (- outer inner))
                                                            (+ anthe/window-radius inner))))
      (xcb:+request exwm--connection (make-instance 'xcb:MapWindow :window id)))))

(defun anthe/window-edge--draw ()
  "Put the edge around the window to edge, or hide it."
  (when (bound-and-true-p exwm--connection)
    (let ((window (anthe/window-edge--window)))
      (if (not window)
          (dolist (entry anthe/window-edge--layers)
            (xcb:+request exwm--connection (make-instance 'xcb:UnmapWindow :window (cadr entry))))
        (pcase-let* ((frame (window-frame window))
                     (`(,left ,top ,right ,bottom) (window-pixel-edges window))
                     (`(,margin-left . ,margin-right) (anthe/window-gaps--margins window))
                     (edge anthe/window-edge-width)
                     ;; The window as kept (`anthe/window-gaps--rectangles')
                     (rect (list (+ left margin-left) top
                                 (- right (window-right-divider-width window) margin-right)
                                 (- bottom (window-bottom-divider-width window)))))
          (anthe/window-edge--ring 'edge frame rect 0 edge)
          (if anthe/window-edge-glow
              (anthe/window-edge--ring 'glow frame rect edge (+ edge (car anthe/window-edge-glow)))
            (anthe/window-edge--destroy 'glow))))
      (xcb:flush exwm--connection))))

(defun anthe/window-edge--selected (&rest _)
  "Edge the window selected, once this command's changes are done."
  (unless (window-minibuffer-p)
    (setq anthe/window-edge--last (selected-window)))
  (anthe/window-gaps--update))

(defun anthe/window-edge-refresh (&rest _)
  "Make the edge again, in its colour, glow and width now set."
  (interactive)
  (when (bound-and-true-p exwm--connection)
    (anthe/window-edge--destroy)
    (anthe/window-edge--draw)))

(add-hook 'window-selection-change-functions #'anthe/window-edge--selected)
(add-hook 'doom-load-theme-hook #'anthe/window-edge-refresh)
(with-eval-after-load 'exwm-workspace
  (add-hook 'exwm-workspace-switch-hook #'anthe/window-edge--selected))

(provide 'anthe-windows)
;;; anthe-windows.el ends here
