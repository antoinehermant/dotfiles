;;; anthe-popper.el --- Popups at the bottom, a tab each -*- lexical-binding: t; -*-
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Popper shows the vterms, the Python shells, *Messages*, help... as popups
;;  at the bottom of the frame.
;;
;;  The popups belong to the workspace they are made or shown in (Doom's,
;;  persp), not to a project: a vterm stays in its workspace when it changes
;;  directory.  *Messages* and *notifications* belong to none, so are in
;;  all (`anthe/popper-everywhere').
;;  The popup window has a tab line, the workspace's popups a tab each in a
;;  fixed order, an icon for their kind, the one shown highlighted as in the
;;  top bar; a click shows one.
;;
;;  M-` shows the popup, then the next tab, and so on; M-~ (M-S-`) the
;;  previous one.  It takes the tabs as they are, so a popup is never left
;;  out (popper's own cycle forgot those not yet closed once).
;;  SPC v s splits the popup: a second popup beside it, at the bottom too
;;  (SPC v s again closes the one not selected).  SPC ` hides or shows the
;;  popups, both when split.
;;  agent-shell's compose buffer is a popup too, on the right, beside its
;;  shell (anthe-agents.el closes it on sending).
;;
;;; Code:

(add-to-list 'load-path "~/.config/emacs/.local/straight/repos/popper/")
(use-package! popper
  :bind (("M-`"   . popper-cycle)
         ("M-~"   . anthe/popper-cycle-back)
         ("C-M-`" . popper-toggle-type))
  :init
  (setq popper-reference-buffers
        '("^\\*Messages\\*"
          "^Output\\*"
          "^\\*Async Shell Command\\*"
          "^\\*vterm"
          "^\\*Python"
          "^\\*compilation"
          "*doom eval*"
          anthe-notifications-mode
          help-mode
          compilation-mode
          "\\*eshell*\\*$" eshell-mode
          "\\*vterm*\\*$" vterm-mode
          ;; agent-shell's compose buffer, on the right (below)
          agent-shell-viewport-edit-mode agent-shell-viewport-view-mode))
  (setq popper-display-function #'anthe/popper-display)
  (popper-mode +1))

(defvar anthe/popper-right-modes '(agent-shell-viewport-edit-mode agent-shell-viewport-view-mode)
  "The popups shown on the right, beside what they belong to, not at the bottom.")

(defvar anthe/popper-right-width 0.4)

(defun anthe/popper-display (buffer &optional alist)
  "Show the popup BUFFER at the bottom, or on the right: agent-shell's
compose buffer, beside its shell (`anthe/popper-right-modes')."
  (if (memq (buffer-local-value 'major-mode buffer) anthe/popper-right-modes)
      (select-window
       (display-buffer-in-side-window
        buffer (append alist `((side . right) (slot . 0)
                               (window-width . ,anthe/popper-right-width)))))
    (popper-select-popup-at-bottom buffer alist)))

(map! :leader
      :desc "popper" "`" #'anthe/popper-toggle
      :desc "Split the popup" "v s" #'anthe/popper-split)

;;; The workspace's popups

(defvar anthe/popper-everywhere '("\\`\\*Messages\\*\\'" "\\`\\*notifications\\*\\'")
  "The popups in every workspace, never added to one: their names' regexps.")

(defun anthe/popper-everywhere-p (buffer)
  (let ((name (buffer-name buffer)))
    (seq-some (lambda (regexp) (string-match-p regexp name)) anthe/popper-everywhere)))

(defun anthe/popper-group ()
  "The popups' group: the current workspace."
  (if (bound-and-true-p persp-mode) (+workspace-current-name) "main"))

(setq popper-group-function #'anthe/popper-group)

(defun anthe/popper-attach-h ()
  "A popup buffer made (a vterm, a Python shell...) joins the current workspace."
  (when (and (bound-and-true-p persp-mode)
             (popper-popup-p (current-buffer))
             (not (anthe/popper-everywhere-p (current-buffer)))
             (not (persp-contain-buffer-p (current-buffer))))
    (persp-add-buffer (current-buffer) (get-current-persp) nil)))

(add-hook 'after-change-major-mode-hook #'anthe/popper-attach-h)

(defun anthe/kill-buffer-for-good (buffer)
  "Kill BUFFER, also when other workspaces have it: persp-mode would only
take it out of the current one, a dead terminal left in the others."
  (when (buffer-live-p buffer)
    (let ((kill-buffer-query-functions
           (remq 'persp-kill-buffer-query-function kill-buffer-query-functions)))
      (kill-buffer buffer))))

(defun anthe/popper-buffers ()
  "The popups of the current workspace, and those of every one, in
a fixed order: by name, numbers as numbers (vterm<2> before vterm<10>)."
  (sort (seq-filter (lambda (buffer)
                      (and (popper-popup-p buffer)
                           (not (eq (buffer-local-value 'popper-popup-status buffer) 'raised))
                           (or (not (bound-and-true-p persp-mode))
                               (anthe/popper-everywhere-p buffer)
                               (persp-contain-buffer-p buffer)
                               (null (persp--buffer-in-persps buffer)))))
                    (buffer-list))
        (lambda (a b) (string-version-lessp (buffer-name a) (buffer-name b)))))

(defun anthe/popper-windows ()
  "The popup windows open in this frame, left to right."
  (sort (seq-filter (lambda (window)
                      (memq (buffer-local-value 'popper-popup-status (window-buffer window))
                            '(popup user-popup)))
                    (window-list nil 'no-mini))
        (lambda (a b) (< (car (window-edges a)) (car (window-edges b))))))

(defun anthe/popper-window ()
  "The popup window open in this frame, if any: the selected one if a popup."
  (let ((windows (anthe/popper-windows)))
    (car (or (memq (selected-window) windows) windows))))

(defun anthe/popper-cycle (&optional count)
  "Show the popups, or the COUNTth next tab in the popup (backwards if
negative), skipping those shown in another popup window."
  (interactive "p")
  (let* ((buffers (anthe/popper-buffers))
         (window (anthe/popper-window)))
    (cond
     ((null buffers) (message "No popup in this workspace"))
     ((null window) (anthe/popper-show))
     (t
      (let* ((others (mapcar #'window-buffer (remq window (anthe/popper-windows))))
             (free (seq-remove (lambda (buffer) (memq buffer others)) buffers))
             (index (or (cl-position (window-buffer window) free) 0))
             (next (nth (mod (+ index (or count 1)) (length free)) free)))
        (set-window-buffer window next)
        (select-window window))))))

(defun anthe/popper-cycle-back (&optional count)
  "Show the popups, or the COUNTth previous tab in the popup."
  (interactive "p")
  (anthe/popper-cycle (- (or count 1))))

;;; Two popups side by side

(defvar anthe/popper--shown nil
  "Per workspace, the popups last shown (left to right) and the one selected,
shown again together by `anthe/popper-toggle' and M-`.")

(defun anthe/popper--beside (buffer &optional window)
  "Show BUFFER in a window on the right of the popup WINDOW, and return it:
the bottom side's next slot, or WINDOW split when not at the side (a popup
shown in a window of its own)."
  (setq window (or window (anthe/popper-window)))
  (if (window-parameter window 'window-side)
      (display-buffer-in-side-window
       buffer `((side . bottom) (slot . 1) (window-height . ,popper-window-height)))
    (let ((new (split-window window nil 'right)))
      (set-window-buffer new buffer)
      new)))

(defun anthe/popper-split ()
  "A second popup beside the popup: the next tab not shown.
When split already, close the popup window not selected."
  (interactive)
  (let ((windows (anthe/popper-windows)))
    (cond
     ((null windows) (user-error "No popup shown"))
     ((cdr windows)
      (let ((keep (anthe/popper-window)))
        (dolist (window (remq keep windows))
          (delete-window window))
        (select-window keep)))
     (t
      (let* ((window (car windows))
             (buffers (anthe/popper-buffers))
             (index (or (cl-position (window-buffer window) buffers) 0))
             (next (nth (mod (1+ index) (length buffers)) buffers)))
        (if (eq next (window-buffer window))
            (user-error "No other popup in this workspace")
          (select-window (anthe/popper--beside next window))))))))

(defun anthe/popper-show ()
  "Show the popups last shown in this workspace, else the one used last."
  (let* ((buffers (anthe/popper-buffers))
         (shown (cdr (assoc (anthe/popper-group) anthe/popper--shown)))
         (layout (seq-filter (lambda (buffer) (memq buffer buffers)) (car shown))))
    (if (null layout)
        ;; The one used last
        (pop-to-buffer (seq-find (lambda (buffer) (memq buffer buffers)) (buffer-list)))
      (pop-to-buffer (car layout))
      (let ((first (selected-window)))
        (dolist (buffer (cdr layout))
          (anthe/popper--beside buffer first))
        (select-window (or (get-buffer-window (cdr shown)) first))))))

(defun anthe/popper-toggle ()
  "Hide the popups shown, both when split, or show them again."
  (interactive)
  (if-let* ((windows (anthe/popper-windows)))
      (let ((selected (window-buffer (anthe/popper-window))))
        (setf (alist-get (anthe/popper-group) anthe/popper--shown nil nil #'equal)
              (cons (mapcar #'window-buffer windows) selected))
        (dolist (window windows)
          (popper--delete-popup window)))
    (if (anthe/popper-buffers)
        (anthe/popper-show)
      (message "No popup in this workspace"))))

;; A popup killed (`exit' in its terminal): its window shows the next tab,
;; else the one before, as a browser does, rather than closing; it closes
;; with the workspace's last popup (*Messages* and *notifications*, in every
;; workspace, not counted), or the last one not shown beside
(defun anthe/popper-kill-next-h ()
  "Before a popup buffer dies, show the next popup in its windows."
  (let ((buffer (current-buffer)))
    (when (popper-popup-p buffer)
      (dolist (window (anthe/popper-windows))
        (when (eq (window-buffer window) buffer)
          (let* ((buffers (anthe/popper-buffers))
                 (index (or (cl-position buffer buffers) 0))
                 (beside (mapcar #'window-buffer (remq window (anthe/popper-windows))))
                 ;; Not *Messages* nor *notifications*, always there
                 (free (seq-remove (lambda (other) (or (eq other buffer) (memq other beside)
                                                       (anthe/popper-everywhere-p other)))
                                   buffers))
                 (next (or (seq-find (lambda (other) (> (cl-position other buffers) index)) free)
                           (car (last free)))))
            (when next
              (set-window-buffer window next))))))))

(add-hook 'kill-buffer-hook #'anthe/popper-kill-next-h)

(define-key global-map [remap popper-cycle] #'anthe/popper-cycle)
(define-key global-map [remap popper-toggle] #'anthe/popper-toggle)

;;; The tabs

(defun anthe/popper-tab-name (buffer &optional _buffers)
  "BUFFER's tab: its kind's icon and its name, without the stars, its number
after a space (vterminal<2>: vterm 2)."
  (let ((name (string-trim (thread-last (buffer-name buffer)
                             (string-replace "vterminal" "vterm")
                             (replace-regexp-in-string "<\\([0-9]+\\)>" " \\1"))
                           "[ *]+" "[ *]+")))
    (concat " "
            (or (and (display-graphic-p)
                     (with-current-buffer buffer
                       (ignore-errors (nerd-icons-icon-for-mode major-mode))))
                "")
            " " name " ")))

(defun anthe/popper-tabs-h (&rest _)
  "A tab line on the popups shown, and the popups in the current workspace."
  (dolist (window (window-list nil 'no-mini))
    (let ((buffer (window-buffer window)))
      (when (memq (buffer-local-value 'popper-popup-status buffer) '(popup user-popup))
        (when (and (bound-and-true-p persp-mode)
                   (not (anthe/popper-everywhere-p buffer))
                   (not (persp-contain-buffer-p buffer)))
          (persp-add-buffer buffer (get-current-persp) nil))
        (with-current-buffer buffer
          (unless (bound-and-true-p tab-line-mode)
            (setq-local tab-line-tabs-function #'anthe/popper-buffers
                        tab-line-tab-name-function #'anthe/popper-tab-name
                        tab-line-close-button-show nil
                        tab-line-new-button-show nil
                        tab-line-switch-cycling t)
            (tab-line-mode 1)))))))

(require 'tab-line)
(advice-add 'popper--update-popups :after #'anthe/popper-tabs-h)

;; Raised to a window of its own, no more tabs
(advice-add 'popper-raise-popup :after
            (lambda (&optional buffer)
              (with-current-buffer (or buffer (current-buffer))
                (tab-line-mode -1)))
            '((name . anthe/popper-no-tabs)))

(defun anthe/popper-colours (&rest _)
  "The tabs as the top bar's workspaces."
  (when (facep 'tab-line)
    (let ((background (face-background 'mode-line nil t)))
      (set-face-attribute 'tab-line nil :background background
                          :foreground (face-foreground 'mode-line nil t)
                          :box nil :inherit 'unspecified :height 1.0)
      (set-face-attribute 'tab-line-tab-inactive nil :background background
                          :foreground (face-foreground (if (facep 'anthe-bar-workspace)
                                                           'anthe-bar-workspace
                                                         'shadow)
                                                       nil t)
                          :box nil :inherit 'unspecified)
      ;; The tab shown: in the bar's colour while the popup is selected,
      ;; grey otherwise (tab-line's own grey cleared from the first)
      (set-face-attribute 'tab-line-tab-current nil :box nil :weight 'bold
                          :background 'unspecified :foreground 'unspecified
                          :inherit (if (facep 'anthe-bar-current-workspace)
                                       'anthe-bar-current-workspace
                                     'highlight))
      (set-face-attribute 'tab-line-tab nil :box nil :weight 'bold :inherit 'unspecified
                          :background (face-foreground 'shadow nil t)
                          :foreground (face-foreground 'default nil t))
      (set-face-attribute 'tab-line-tab-special nil :slant 'normal)
      (set-face-attribute 'tab-line-highlight nil :box nil :inherit 'highlight))))

(with-eval-after-load 'tab-line
  (anthe/popper-colours)
  (add-hook 'doom-load-theme-hook #'anthe/popper-colours))

(provide 'anthe-popper)
;;; anthe-popper.el ends here
