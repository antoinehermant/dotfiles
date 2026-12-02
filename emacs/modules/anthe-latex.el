;;; anthe-latex.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2026 anthe
;;
;; Author: anthe <anthe@inspiron>
;; Maintainer: anthe <anthe@inspiron>
;; Created: February 15, 2026
;; Modified: February 15, 2026
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/anthe-latex
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:


(setq org-latex-pdf-process
      '("pdflatex -interaction nonstopmode -output-directory %o %f"
        "biber %b"
        "pdflatex -interaction nonstopmode -output-directory %o %f"
        "pdflatex -interaction nonstopmode -output-directory %o %f"))

(setq +latex-viewers '(pdf-tools evince sumatrapdf zathura okular))

(require 'tex-site)
(add-to-list 'auto-mode-alist '("\\.tex\\'" . LaTeX-mode))

; (add-to-list 'load-path "/home/anthe/.config/emacs/.local/other/org-fragtog/")
(use-package org-fragtog)
(add-hook 'org-mode-hook 'org-fragtog-mode)

;;; Equations in Org: all rendered at once, in the background
;; Org renders each fragment by itself, a LaTeX and a dvisvgm run each: a
;; note with 45 equations took 12 s to open.  As tecosaur's
;; org-latex-preview does, those missing are written in one LaTeX document,
;; a page each, made in one run, and dvisvgm makes every page; Emacs goes on
;; meanwhile.  The images go in Org's cache under Org's own names, and Org
;; then shows them as usual, at once.  One fragment alone (org-fragtog) is
;; left to Org.  SVG: sharp at any size.

(setq org-preview-latex-default-process 'dvisvgm)
;; The size of the text around (was 1.5), and no background of their own
(setq org-format-latex-options
      (org-combine-plists org-format-latex-options '(:scale 1.0 :background "Transparent")))

(defvar anthe-latex--batching nil
  "Non-nil while Org places the images just made, to let it.")

(defun anthe-latex--colour (option face)
  "The colour OPTION of `org-format-latex-options' (:foreground or
:background) for a fragment in FACE, as Org works it out."
  (let ((colour (plist-get org-format-latex-options option))
        (attribute (if (eq option :foreground) :foreground :background)))
    (cond ((eq colour 'auto) (face-attribute face attribute nil 'default))
          ((eq colour 'default) (face-attribute 'default attribute nil))
          (t colour))))

(defun anthe-latex--missing (prefix beg end dir)
  "The fragments between BEG and END shown without their image made yet,
each as (VALUE FILE FG BG), FILE the image Org looks for, by PREFIX in DIR."
  (let ((math "\\$\\|\\\\[([]\\|^[ \t]*\\\\begin{[A-Za-z0-9*]+}")
        (missing nil))
    (save-excursion
      (goto-char (or beg (point-min)))
      (while (re-search-forward math end t)
        (unless (eq (get-char-property (point) 'org-overlay-type) 'org-latex-overlay)
          (let ((context (org-element-context)))
            (when (org-element-type-p context '(latex-environment latex-fragment))
              (let* ((value (org-element-property :value context))
                     (face (save-excursion (goto-char (org-element-begin context))
                                           (face-at-point)))
                     (fg (anthe-latex--colour :foreground face))
                     (bg (anthe-latex--colour :background face))
                     ;; Org's name for it (`org-format-latex')
                     (hash (sha1 (prin1-to-string
                                  (list org-format-latex-header
                                        org-latex-default-packages-alist
                                        org-latex-packages-alist
                                        org-format-latex-options
                                        'forbuffer value fg bg))))
                     (file (format "%s_%s.svg" (expand-file-name prefix dir) hash)))
                (unless (or (file-exists-p file) (assoc value missing))
                  (push (list value file fg bg) missing))))
            (goto-char (max (point) (org-element-end context)))))))
    (nreverse missing)))

(defun anthe-latex--document (fragments)
  "A LaTeX document of FRAGMENTS, a page each, as Org writes one alone."
  (concat
   (org-latex-make-preamble
    (org-export-get-environment (org-export-get-backend 'latex))
    org-format-latex-header 'snippet)
   "\n\\begin{document}\n"
   (mapconcat
    (pcase-lambda (`(,value ,_file ,fg ,bg))
      (let ((bg (and bg (not (equal bg "Transparent"))
                     (if (eq bg 'default) (org-latex-color :background)
                       (org-latex-color-format bg)))))
        (concat "\\definecolor{fg}{rgb}{"
                (if (eq fg 'default) (org-latex-color :foreground) (org-latex-color-format fg))
                "}%\n"
                (when bg (concat "\\definecolor{bg}{rgb}{" bg "}\\pagecolor{bg}%\n"))
                ;; A page even if the fragment draws nothing, else the
                ;; pages and the fragments would part
                "\\null{\\color{fg}\n" (string-trim-right value) "%\n}\n\\clearpage\n")))
    fragments "")
   "\\end{document}\n"))

(defun anthe-latex--render (fragments buffer then)
  "Make the images of FRAGMENTS in one LaTeX and one dvisvgm run, in the
background, then call THEN in BUFFER if each was made."
  (let* ((dir (make-temp-file "org-latex-batch" t))
         (tex (expand-file-name "batch.tex" dir))
         (info (cdr (assq 'dvisvgm org-preview-latex-process-alist)))
         (dpi (* (car (plist-get info :image-size-adjust))
                 (plist-get org-format-latex-options :scale)
                 (org--get-display-dpi))))
    ;; The preamble is Org's, worked out in an Org buffer (the buffer's own
    ;; #+LATEX_HEADER lines, in Org)
    (let ((document (if (derived-mode-p 'org-mode)
                        (anthe-latex--document fragments)
                      (with-temp-buffer
                        (let ((org-mode-hook nil)) (delay-mode-hooks (org-mode)))
                        (anthe-latex--document fragments)))))
      (with-temp-file tex (insert document)))
    (make-process
     :name "org-latex-batch" :buffer nil :noquery t :connection-type 'pipe
     :command (list "sh" "-c"
                    (format "cd %s && latex -interaction nonstopmode batch.tex >/dev/null; \
dvisvgm batch.dvi --page=1- --no-fonts --exact-bbox --scale=%s --output='page-%%p.svg' >/dev/null 2>&1"
                            (shell-quote-argument dir) (/ dpi 140.0)))
     :sentinel
     (lambda (process _event)
       (unless (process-live-p process)
         (let ((pages (sort (directory-files dir t "\\`page-[0-9]+\\.svg\\'")
                            :key (lambda (f) (string-to-number
                                              (replace-regexp-in-string "[^0-9]" "" (file-name-nondirectory f)))))))
           (if (/= (length pages) (length fragments))
               (message "LaTeX previews: %d of %d made at once, the rest one by one"
                        (length pages) (length fragments))
             (cl-loop for page in pages for fragment in fragments
                      do (make-directory (file-name-directory (nth 1 fragment)) t)
                      (copy-file page (nth 1 fragment) t)))
           (delete-directory dir t)
           (when (buffer-live-p buffer)
             (with-current-buffer buffer (funcall then)))))))))

(defun anthe-latex--format-a (fn prefix &optional beg end dir overlays msg forbuffer type)
  "Org's previews in a buffer: those missing made all at once first, in
the background (`anthe-latex--render'), then shown by Org from its cache."
  (let ((missing (and overlays forbuffer (eq type 'dvisvgm) (not anthe-latex--batching)
                      (display-graphic-p)
                      (anthe-latex--missing prefix beg end dir))))
    (if (< (length missing) 2)
        (funcall fn prefix beg end dir overlays msg forbuffer type)
      (let ((from (copy-marker (or beg (point-min))))
            (to (copy-marker (or end (point-max)) t)))
        (message "LaTeX previews: making %d…" (length missing))
        (anthe-latex--render
         missing (current-buffer)
         (lambda ()
           (let ((anthe-latex--batching t))
             (save-excursion
               (funcall fn prefix (marker-position from) (marker-position to)
                        dir overlays msg forbuffer type)))
           (message "LaTeX previews: done")))))))

(advice-add 'org-format-latex :around #'anthe-latex--format-a)

;;; Size: with the text's zoom (C-= and C--), and as wide as their source in
;;; a table, its columns aligned on it

(defun anthe-latex--pad (ov)
  "In a table, OV's image followed by a space as wide as what its source
takes more: Org aligns the columns on the source."
  (overlay-put ov 'after-string nil)
  (when (save-excursion (goto-char (overlay-start ov)) (org-at-table-p))
    (let* ((source (string-width (buffer-substring-no-properties (overlay-start ov) (overlay-end ov))))
           ;; The table's font in a window of the buffer, at its zoom
           (window (get-buffer-window nil t))
           (char (if window (window-font-width window 'org-table)
                   (round (* (frame-char-width) (anthe-latex--scale)))))
           (pad (- (* source char) (car (image-size (overlay-get ov 'display) t)))))
      (when (> pad 0)
        (overlay-put ov 'after-string (propertize " " 'display `(space :width (,pad))))))))

(defun anthe-latex--scale ()
  "The images' scale for the buffer's text zoom."
  (if (bound-and-true-p text-scale-mode)
      (expt text-scale-mode-step text-scale-mode-amount)
    1.0))

(defun anthe-latex--overlay-a (&rest _)
  "The preview just made, at the zoom, see-through, and padded in a table.
Emacs draws an SVG on its background colour, and an image on a see-through
frame (`anthe/transparency') opaque, but where it has a mask: the mask
made from that colour, its corners', lets the frame's transparency in."
  (when-let* ((ov (seq-find (lambda (o) (eq (overlay-get o 'org-overlay-type) 'org-latex-overlay))
                            (overlays-at (1- (point))))))
    (overlay-put ov 'display (append (overlay-get ov 'display)
                                     (list :scale (anthe-latex--scale) :mask 'heuristic)))
    (anthe-latex--pad ov)))

(advice-add 'org-place-formula-image :after #'anthe-latex--overlay-a)

(defun my/text-scale-adjust-latex-previews ()
  "Adjust the size of latex preview fragments when changing the
buffer's text scale."
  (pcase major-mode
    ('latex-mode
     (dolist (ov (overlays-in (point-min) (point-max)))
       (if (eq (overlay-get ov 'category)
               'preview-overlay)
           (my/text-scale--resize-fragment ov))))
    ('org-mode
     (dolist (ov (overlays-in (point-min) (point-max)))
       (when (eq (overlay-get ov 'org-overlay-type)
                 'org-latex-overlay)
         (my/text-scale--resize-fragment ov)
         (anthe-latex--pad ov))))))

(defun my/text-scale--resize-fragment (ov)
  (overlay-put
   ov 'display
   (cons 'image
         (plist-put
          (cdr (overlay-get ov 'display))
          :scale (anthe-latex--scale)))))

(add-hook 'text-scale-mode-hook #'my/text-scale-adjust-latex-previews)

;;; Equations outside Org (the agent-shell compose buffer): $…$, $$…$$, \(…\)
;;; and \[…\] shown as images, made as Org's (`anthe-latex--render', Org's
;;; cache); the source shown while the cursor is in one, as org-fragtog

(defconst anthe-latex--text-math
  (rx (or (group-n 1 "$$" (+? anything) "$$")
          (group-n 1 "\\[" (+? anything) "\\]")
          (group-n 1 "\\(" (+? anything) "\\)")
          ;; $…$ as pandoc's: no space inside its ends, no digit after, so
          ;; "$5 and $10" stays text
          (seq (or bol (not (any "$\\")))
               (group-n 1 "$" (or (not (any " \t\n$\\"))
                                  (seq (not (any " \t\n$"))
                                       (*? (not (any "$\n")))
                                       (not (any " \t\n\\"))))
                        "$")
               (or eol (not digit)))))
  "An equation in text, its group 1.")

(defun anthe-latex--text-fragments ()
  "The equations of the buffer, each (BEG END VALUE FILE FG BG), FILE the
image Org would name it (its cache, shared)."
  (let ((fg (face-attribute 'default :foreground nil))
        (bg "Transparent")
        (dir (file-name-directory (concat org-preview-latex-image-directory "org-ltximg")))
        (fragments nil))
    (save-excursion
      (goto-char (point-min))
      (while (re-search-forward anthe-latex--text-math nil t)
        (let* ((beg (match-beginning 1)) (end (match-end 1))
               (value (match-string-no-properties 1))
               (hash (sha1 (prin1-to-string
                            (list org-format-latex-header
                                  org-latex-default-packages-alist
                                  org-latex-packages-alist
                                  org-format-latex-options 'forbuffer value fg bg)))))
          ;; From the equation's end: what ends the match may start the next
          (goto-char end)
          (push (list beg end value (expand-file-name (format "org-ltximg_%s.svg" hash) dir) fg bg)
                fragments))))
    (nreverse fragments)))

(defvar-local anthe-latex--text-timer nil)
(defvar-local anthe-latex--text-at nil
  "The start of the equation the cursor is in, shown as source.")

(defun anthe-latex--text-place (buffer)
  "Show BUFFER's equations whose image is made, but the one at the cursor."
  (when (buffer-live-p buffer)
    (with-current-buffer buffer
      (remove-overlays (point-min) (point-max) 'anthe-latex-text t)
      (setq anthe-latex--text-at nil)
      (pcase-dolist (`(,beg ,end ,_value ,file . ,_) (anthe-latex--text-fragments))
        (if (and (>= (point) beg) (<= (point) end))
            (setq anthe-latex--text-at beg)
          (when (file-exists-p file)
            (let ((ov (make-overlay beg end nil t nil)))
              (overlay-put ov 'anthe-latex-text t)
              (overlay-put ov 'evaporate t)
              (overlay-put ov 'display
                           (list 'image :type 'svg :file file :ascent 'center
                                 :scale (anthe-latex--scale) :mask 'heuristic)))))))))

(defun anthe-latex--text-refresh (&optional buffer)
  "Make BUFFER's missing equations, all at once, then show them."
  (let ((buffer (or buffer (current-buffer))))
    (when (buffer-live-p buffer)
      (with-current-buffer buffer
        (setq anthe-latex--text-timer nil)
        (let ((missing (seq-uniq
                        (seq-remove (lambda (f) (file-exists-p (nth 3 f)))
                                    (mapcar #'cddr (anthe-latex--text-fragments)))
                        (lambda (a b) (equal (nth 1 a) (nth 1 b))))))
          (anthe-latex--text-place buffer)
          (when missing
            (anthe-latex--render missing buffer
                                 (lambda () (anthe-latex--text-place buffer)))))))))

(defun anthe-latex--text-later (&rest _)
  "Make and show the equations once the typing pauses."
  (when (timerp anthe-latex--text-timer) (cancel-timer anthe-latex--text-timer))
  (setq anthe-latex--text-timer
        (run-with-idle-timer 0.5 nil #'anthe-latex--text-refresh (current-buffer))))

(defun anthe-latex--text-moved ()
  "The equation at the cursor as source, the one left as image again."
  (let ((at (seq-some (lambda (ov) (and (overlay-get ov 'anthe-latex-text) (overlay-start ov)))
                      (overlays-in (max (point-min) (1- (point))) (min (point-max) (1+ (point)))))))
    (when (or at anthe-latex--text-at)
      (anthe-latex--text-place (current-buffer)))))

(define-minor-mode anthe-latex-text-preview-mode
  "Show the equations of a text buffer ($…$, $$…$$, \\(…\\), \\[…\\]) as
images, the one at the cursor as source."
  :lighter nil
  (if anthe-latex-text-preview-mode
      (progn
        (add-hook 'after-change-functions #'anthe-latex--text-later nil t)
        (add-hook 'post-command-hook #'anthe-latex--text-moved nil t)
        (anthe-latex--text-refresh))
    (remove-hook 'after-change-functions #'anthe-latex--text-later t)
    (remove-hook 'post-command-hook #'anthe-latex--text-moved t)
    (remove-overlays (point-min) (point-max) 'anthe-latex-text t)))

(add-hook 'agent-shell-viewport-edit-mode-hook #'anthe-latex-text-preview-mode)

;; (use-package org-latex-impatient
;;   :defer t
;;   :hook (org-mode . org-latex-impatient-mode)
;;   :init
;;   (setq org-latex-impatient-tex2svg-bin
;;         ;; location of tex2svg executable
;;         "~/node_modules/mathjax-node-cli/bin/tex2svg"))

(add-hook 'bibtex-mode-hook (lambda () (setq format-on-save nil)))

(provide 'anthe-latex)
;;; anthe-latex.el ends here
