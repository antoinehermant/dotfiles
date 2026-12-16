;; Place your private configuration here! Remember, you do not need to run 'doom sync' after modifying this file! Some functionality uses this to identify you, e.g. GPG configuration, email clients, file templates and snippets. It is optional. (setq user-full-name "John Doe" user-mail-address "john@doe.com") Doom exposes five (optional) variables for controlling fonts in Doom: - `doom-font' -- the primary font to use - `doom-variable-pitch-font' -- a non-monospace font (where applicable) - `doom-big-font' -- used for `doom-big-font-mode'; use this for presentations or streaming. - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
;;

;; The theme is anthe-night-owl, from the dotfiles: Doom loads `doom-theme'
;; once this file is read, from the folders of `custom-theme-load-path'
(add-to-list 'custom-theme-load-path "~/.dotfiles/emacs/themes/anthe-night-owl/")
(setq doom-theme 'anthe-night-owl)

;; These colours are the night owl's: Light Owl and the others keep their own
(custom-theme-set-faces! 'anthe-night-owl
  '(org-level-2 :foreground "#C792EA" )
  '(org-list-dt :foreground "#F78C6C" :weight bold)
  )

;; Removes the background color that was set in the early init (which turns the annoying white splash screen from vanilla emacs to a color)
(setq default-frame-alist (assq-delete-all 'background-color default-frame-alist))
(setq default-frame-alist (assq-delete-all 'foreground-color default-frame-alist))

;; The garbage collector: Doom's settings (modules/doom/init.el) wait for a
;; package `gcmh-mode', never loaded (it is `gcmh'), which left gcmh's own:
;; 1 GB between collections while typing (Emacs at 1.2 GB), 800 kB once idle
;; 15 s, so a 90 ms pause every 2 s while watching vterm or btop.  Doom's,
;; and 16 MB idle: a pause every half minute or so then.
(after! gcmh
  (setq gcmh-idle-delay 'auto
        gcmh-auto-idle-delay-factor 10
        gcmh-high-cons-threshold (* 64 1024 1024)
        gcmh-low-cons-threshold (* 16 1024 1024)))


;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
;; (setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `after!' block, otherwise Doom's defaults may override your settings. E.g.
;;
;;   (after! PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look up their documentation).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `use-package!' for configuring packages
;; - `after!' for running code after a package has loaded
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.


;; ---------------------------- GUI configuration -------------------------------------
;; (set-frame-parameter (selected-frame) 'alpha '(90 . 90))  ; Adjust transparency

;; (set-frame-parameter nil 'alpha-background 95)
;; (add-to-list 'default-frame-alist '(alpha-background . 95))

;; FIXME: not sure if this does anything usefull, need to check. Or at least it does not allow to retrieve environment variables (set in .bashrc) 
;; (use-package! exec-path-from-shell
;;   :ensure t
;;   :config
;;   (when (memq window-system '(mac ns x))
;;   (exec-path-from-shell-initialize)))
;; Not loaded at startup: package.el and straight cost a second (straight
;; makes Doom read packages.el again), and Doom installs the packages anyway
(with-eval-after-load 'package
  (add-to-list 'package-archives
               '("melpa" . "http://melpa.org/packages/") t))

(when (memq window-system '(mac ns x))
  (exec-path-from-shell-initialize))

(setq doom-scratch-initial-major-mode 'org-mode)

(set-face-attribute 'default nil :height 120)
;; (set-face-attribute 'default nil :height 200)

(defun anthe/set-face-height-interactively (height)
  "Set default face height to HEIGHT interactively."
  (interactive (list (read-number "Height: " (face-attribute 'default :height))))
  (set-face-attribute 'default nil :height height))

(map! :leader
      :desc "Set global face height" "k s f" #'anthe/set-face-height-interactively)

(display-battery-mode)
(display-time-mode)
(display-line-numbers-mode)

;; Relative to the screen lines: a wrapped line counts as the lines it shows,
;; and folded text doesn't count, as j and k move (see evil-respect-visual-line-mode
;; in init.el)
(setq display-line-numbers-type 'visual)

(custom-theme-set-faces! 'anthe-night-owl
  '(line-number :foreground "#ffffff")
  '(line-number-current-line :weight bold :foreground "#51afef" :slant normal) ; Explicitly set slant
  '(font-lock-keyword-face :foreground "#51afef")
  '(font-lock-comment-face :foreground "#5C6370")
  )

;;Ibuffer format

(with-eval-after-load 'ibuffer
  (setq ibuffer-formats '((mark modified read-only locked " "
                           (name 30 30 :left :elide)
                           " "
                           (size 9 -1 :right)
                           " "
                           (mode 16 16 :left :elide)
                           " "
                           (vc-status 12 :left)
                           " " filename-and-process)
                          (mark " "
                                (name 16 -1)
                                " " filename))))

(setq image-use-external-converter t)
(setq image-converter 'imagemagick)

(setq large-file-warning-threshold 100000000)

;; Not asked for a file Emacs doesn't read, which openwith gives to its
;; program (a NetCDF of 600 MB to ncview)
(define-advice abort-if-file-too-large (:around (fn size op-type filename &rest args) anthe-openwith)
  "FN on SIZE, OP-TYPE, FILENAME and ARGS, but not for a file openwith opens."
  (unless (and filename (bound-and-true-p openwith-mode)
               (seq-some (lambda (association) (string-match-p (car association) filename))
                         (bound-and-true-p openwith-associations)))
    (apply fn size op-type filename args)))

;; SPC f f in a shell script: a path made of the script's variables
;; ($W/sutter/..., $RUNDIR/out/$ID.nc) found from their assignments above
;; it (W=..., RUNDIR=${RUNDIR:-.}), else the environment.  One still
;; unknown (set by read, by $(...)) is left for the prompt to fill.
(defun anthe/sh--assignments ()
  "The variables the buffer sets: (NAME VALUE POSITION), in order."
  (let (found)
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward
              (concat "\\(?:^\\|[;&|[:space:]]\\)\\(?:export[ \t]+\\|local[ \t]+\\|readonly[ \t]+\\)?"
                      "\\([A-Za-z_][A-Za-z0-9_]*\\)="
                      "\\(\"[^\"\n]*\"\\|'[^'\n]*'\\|[^ \t\n;&|]*\\)")
              nil t)
        (let ((value (match-string-no-properties 2)))
          (unless (string-prefix-p "$(" value)
            (push (list (match-string-no-properties 1)
                        (if (string-match "\\`\\([\"']\\)\\(.*\\)\\1\\'" value)
                            (match-string 2 value)
                          value)
                        (match-beginning 1))
                  found)))))
    (nreverse found)))

(defun anthe/sh--expand (text before assignments &optional depth)
  "TEXT with the variables set before position BEFORE (ASSIGNMENTS) or
in the environment substituted; the unknown ones kept."
  (let ((depth (or depth 0)))
    (replace-regexp-in-string
     "\\$\\(?:{\\([A-Za-z_][A-Za-z0-9_]*\\)\\(?::?-\\([^}]*\\)\\)?}\\|\\([A-Za-z_][A-Za-z0-9_]*\\)\\)"
     (lambda (match)
       (let* ((name (or (match-string 1 match) (match-string 3 match)))
              (default (match-string 2 match))
              (set (car (last (seq-filter (lambda (a) (and (equal (car a) name) (< (nth 2 a) before)))
                                          assignments))))
              (value (cond ((>= depth 10) nil)
                           (set (anthe/sh--expand (nth 1 set) (nth 2 set) assignments (1+ depth)))
                           ((getenv name)))))
         (cond ((and value (not (string-empty-p value))) value)
               (default (anthe/sh--expand default before assignments (1+ depth)))
               (t match))))
     text t t)))

(defun anthe/sh-file-at-point ()
  "The path at point, its variables expanded, or nil if it has none."
  (when (derived-mode-p 'sh-mode 'bash-ts-mode)
    (save-excursion
      (let* ((chars "^ \t\n\"'=;<>|&()`")
             (start (progn (skip-chars-backward chars) (point)))
             (token (buffer-substring-no-properties start (progn (skip-chars-forward chars) (point))))
             (assignments (anthe/sh--assignments)))
        ;; On a variable's name where it is set: its value
        (when (and (string-match-p "\\`[A-Za-z_][A-Za-z0-9_]*\\'" token) (eq (char-after) ?=))
          (setq token (concat "$" token)))
        (when (string-match-p "\\$" token)
          (anthe/sh--expand token (point) assignments))))))

(define-advice find-file-at-point (:around (fn &optional filename) anthe-sh)
  "In a shell script, the path at point with its variables expanded, in
ffap's prompt as any path: selected in its directory, RET opens it (an
unknown $ID... left to finish)."
  (let ((path (and (not filename) (anthe/sh-file-at-point))))
    (if (null path)
        (funcall fn filename)
      (require 'ffap)
      (funcall fn (ffap-read-file-or-url "Find file or URL: " path)))))

;; Keybindings
(map! :leader
      :desc "Find file at point" "f f" #'find-file-at-point
      :desc "Wrap lines" "t w" #'toggle-truncate-lines
      :desc "async shell" "&" #'async-shell-command)


(provide 'config-core)
;;; config-core.el ends here
