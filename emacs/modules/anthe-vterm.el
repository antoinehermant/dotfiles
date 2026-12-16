;;; anthe-vterm.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2026 anthe
;;
;; Author: anthe <anthe@inspiron>
;; Maintainer: anthe <anthe@inspiron>
;; Created: February 15, 2026
;; Modified: February 15, 2026
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/anthe-vterm
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:

(require 'vterm)
(require 'vterm-toggle)
(require 'multi-vterm)

(defun my-sh-mode-setup ()
  (map! :map sh-mode-map
        :leader
        :desc "Execute region or line in vterm" "v r" #'multi-vterm-execute-region-or-current-line))

(add-hook 'sh-mode-hook #'my-sh-mode-setup)
;; (defun my/vterm-execute-region-or-current-line ()
;;   "Insert text of current line in vterm and execute."
;;   (interactive)
;;   (require 'vterm)
;;   (eval-when-compile (require 'subr-x))
;;   (let ((command (if (region-active-p)
;;                      (string-trim (buffer-substring
;;                                    (save-excursion (region-beginning))
;;                                    (save-excursion (region-end))))
;;                    (string-trim (buffer-substring (save-excursion
;;                                                     (beginning-of-line)
;;                                                     (point))
;;                                                   (save-excursion
;;                                                     (end-of-line)
;;                                                     (point)))))))
;;     (let* ((buf (current-buffer))
;;            (buffer-name (buffer-name buf))
;;            (vterm-buffer-name (concat "*vterm-" buffer-name "*")))
;;       (unless (get-buffer vterm-buffer-name)
;;         (vterm)
;;         (rename-buffer vterm-buffer-name))
;;       (display-buffer vterm-buffer-name t)
;;       (switch-to-buffer-other-window vterm-buffer-name)
;;       (vterm--goto-line -1)
;;       (message command)
;;       (vterm-send-string command)
;;       (vterm-send-return)
;;       (switch-to-buffer-other-window buf)

(setq vterm-max-scrollback 10000)
(setq vterm-kill-buffer-on-exit t)

;; `exit' kills the buffer for good, also when shown in other workspaces
;; (`anthe/kill-buffer-for-good'): vterm's own vterms, and multi-vterm's,
;; whose sentinel replaces vterm's
(defun anthe/vterm-kill-for-good-a (fn &rest args)
  "Run FN with ARGS, a buffer killed in it killed for good."
  (let ((kill-buffer-query-functions
         (remq 'persp-kill-buffer-query-function kill-buffer-query-functions)))
    (apply fn args)))

(advice-add 'vterm--sentinel :around #'anthe/vterm-kill-for-good-a)

(defun anthe/multi-vterm-sentinel (process event)
  "Kill PROCESS's buffer for good when the shell has exited."
  (when (string-match-p "\\(finished\\|exited\\)" event)
    (anthe/kill-buffer-for-good (process-buffer process))))

(advice-add 'multi-vterm-handle-close :override
            (lambda ()
              (when-let ((process (get-buffer-process (current-buffer))))
                (set-process-sentinel process #'anthe/multi-vterm-sentinel)))
            '((name . anthe/multi-vterm-handle-close)))
(setq vterm-toggle-reset-window-configration-after-exit "Do nothing")
(setq vterm-visual-flash-delay 0.1)

;; UNSET mouse drag in evil mode
;; (global-unset-key [drag-mouse-1])
;; (global-set-key [drag-mouse-1])

(defun my-vterm-mode-hook ()
  (setq vterm-mouse-mode 0)
  (setq vterm-scroll-on-output t)
  (setq vterm-scroll-on-keystroke t))

(add-hook 'vterm-mode-hook 'my-vterm-mode-hook)

;; Neovim, or UBELIX (below), in a vterm: every key goes to it, as if the
;; terminal had the keyboard, but C-z, which gives them back to this Emacs
;; (to scroll or copy, say) and back to the terminal again. Neovim tells us
;; when it starts and exits (nvim/lua/config/autocmds.lua, through vterm's
;; \e]51;E sequence). Every key, before evil's, Doom's leader and EXWM's
;; (M-1...M-9, M-`, M-x, C-x, C-g, Escape...): only the super keys and the
;; mouse stay here, the terminal has no use for them. The cursor is the
;; terminal's meanwhile: its Emacs's or Neovim's box and bar.
(defvar-local anthe/vterm-passthrough nil
  "Non-nil while every key of this vterm goes to the terminal.")

(defvar anthe/vterm-passthrough-map
  (let ((map (make-sparse-keymap)))
    (define-key map [t] #'anthe/vterm-passthrough-send)
    (define-key map (kbd "C-z") #'anthe/vterm-passthrough-toggle)
    ;; On the home row: no terminal can send it, so the terminal loses nothing
    (define-key map (kbd "C-'") #'anthe/vterm-passthrough-toggle)
    ;; The kill ring (the clipboard), pasted: a bracketed paste, which the
    ;; terminal's Emacs puts in its own kill ring and yanks
    (define-key map (kbd "C-S-v") #'vterm-yank)
    map)
  "Every key, sent to the terminal, but C-' and C-z.")

(defvar anthe/vterm-passthrough--alist
  `((anthe/vterm-passthrough . ,anthe/vterm-passthrough-map)))

(defun anthe/vterm-passthrough-send ()
  "Send the key typed to the terminal, but the mouse's and the super keys."
  (interactive)
  (let ((event last-command-event)
        (keys (vector last-command-event)))
    (if (or (consp event)
            (seq-intersection (event-modifiers event) '(super hyper)))
        (let* ((anthe/vterm-passthrough nil)
               (command (key-binding keys t)))
          (when (commandp command)
            (setq this-command command)
            (call-interactively command nil keys)))
      ;; vterm's own way to send it (RET, TAB, DEL...), else as typed
      (let ((command (lookup-key vterm-mode-map keys)))
        (if (and (symbolp command)
                 (string-prefix-p "vterm-send-" (symbol-name command)))
            (funcall command)
          (vterm--self-insert))))))

(defvar-local anthe/vterm-cursor 'box
  "The cursor the terminal asked for, its Emacs's or Neovim's.")

(defvar anthe/vterm--evil-cursor nil
  "Non-nil while evil sets the cursor.")

(defun anthe/vterm-cursor-watch (_symbol value operation where)
  "Keep the cursor the terminal asks for (vterm sets `cursor-type')."
  (when (and (eq operation 'set) (bufferp where) (not anthe/vterm--evil-cursor)
             (eq (buffer-local-value 'major-mode where) 'vterm-mode))
    (with-current-buffer where (setq anthe/vterm-cursor value))))

(add-variable-watcher 'cursor-type #'anthe/vterm-cursor-watch)

(defun anthe/vterm-evil-cursor-a (fn &rest args)
  "Evil's cursor, but the terminal's in a vterm whose keys go to it."
  (let ((anthe/vterm--evil-cursor t))
    (if (buffer-local-value 'anthe/vterm-passthrough (or (nth 1 args) (current-buffer)))
        (with-current-buffer (or (nth 1 args) (current-buffer))
          ;; The normal colour, not Emacs state's
          (when (functionp evil-default-cursor) (funcall evil-default-cursor))
          (setq cursor-type anthe/vterm-cursor))
      (apply fn args))))

(advice-add 'evil-refresh-cursor :around #'anthe/vterm-evil-cursor-a)

(defun anthe/vterm-passthrough-toggle (&optional arg)
  "Give every key to the terminal, or back to this Emacs.  With ARG, give
them to the terminal if positive."
  (interactive)
  (let ((on (if arg (> (prefix-numeric-value arg) 0) (not anthe/vterm-passthrough))))
    (setq anthe/vterm-passthrough on)
    (when on
      ;; Before evil's and Doom's maps, added later
      (setq emulation-mode-map-alists
            (cons 'anthe/vterm-passthrough--alist
                  (delq 'anthe/vterm-passthrough--alist emulation-mode-map-alists))))
    (when (bound-and-true-p evil-local-mode)
      (if on (evil-emacs-state) (evil-normal-state)))
    (evil-refresh-cursor)
    (force-mode-line-update)
    (message (if on "Keys to the terminal (C-': back to Emacs)" "Keys to Emacs (C-': to the terminal)"))))

;; Who has the keys, on the vterm's mode line: the message above is gone at
;; the next key, which the terminal takes.  A line always there, so that
;; switching doesn't resize the terminal (tmux and its Emacs redrawn).
(defface anthe/vterm-passthrough-face
  '((t :inherit warning :weight bold))
  "The mode line's word while the terminal has the keys.")

(defun anthe/vterm-mode-line-state ()
  "Who has the keys of this vterm, for its mode line."
  (if anthe/vterm-passthrough
      (propertize " ⌨ Keys to the terminal · C-' back to Emacs " 'face 'anthe/vterm-passthrough-face)
    (propertize " Keys to Emacs · C-' to the terminal " 'face 'shadow)))

(defun anthe/vterm-mode-line-h ()
  "A short mode line for a vterm: its name and who has the keys."
  (setq-local mode-line-format
              '(" " mode-line-buffer-identification " " (:eval (anthe/vterm-mode-line-state)))))

(add-hook 'vterm-mode-hook #'anthe/vterm-mode-line-h 90)

(defun anthe/vterm-raw (on)
  "Give every key to the terminal when ON is \"on\", back to evil, inserting,
else."
  (anthe/vterm-passthrough-toggle (if (equal on "on") 1 -1))
  (when (and (not (equal on "on")) (bound-and-true-p evil-local-mode))
    (evil-insert-state)))

(add-to-list 'vterm-eval-cmds '("anthe/vterm-raw" anthe/vterm-raw))

;; What a terminal's program copies (OSC 52: UBELIX's Emacs's yank, through
;; tmux; Neovim's) comes into the kill ring and the clipboard
(setq vterm-enable-manipulate-selection-data-by-osc52 t)

;; UBELIX's tmux session (bin/hpc-session, on the hpc branch) in a vterm:
;; when it attaches, it tells us as Neovim does. The buffer is then UBELIX,
;; every key goes there, to its Emacs or Neovim, C-z gives them back to
;; this Emacs and to UBELIX again. Detached, or the
;; connection lost (`hpc' on the laptop says so), evil has them again.
(defvar-local anthe/vterm-hpc-attached nil
  "Non-nil while this vterm shows UBELIX's tmux session.")

(defun anthe/vterm-hpc (on)
  "UBELIX's session attached in this vterm when ON is \"on\", left else."
  (setq anthe/vterm-hpc-attached (equal on "on"))
  (if anthe/vterm-hpc-attached
      (unless (equal (buffer-name) "UBELIX")
        (rename-buffer "UBELIX" t))
    (when (equal (buffer-name) "UBELIX")
      (rename-buffer "UBELIX (left)" t)))
  (anthe/vterm-raw on))

(add-to-list 'vterm-eval-cmds '("anthe/vterm-hpc" anthe/vterm-hpc))

;; UBELIX's Emacs, in the terminal, draws no image, PDF nor video: it asks
;; this Emacs to show them (config-hpc.el, on the hpc branch), through tmux.
;; They are copied into ~/.cache/ubelix/ (again only if changed), then
;; opened as any file here, beside the terminal.
(defvar anthe/vterm-hpc-view-extensions
  '("png" "jpg" "jpeg" "gif" "svg" "webp" "bmp" "tif" "tiff" "eps" "pdf"
    "mp4" "m4v" "mkv" "webm" "mov" "avi" "mpg" "mpeg" "ogv"
    "mp3" "wav" "flac" "ogg")
  "What UBELIX's Emacs may have shown here.")

(defun anthe/vterm-hpc-view (host file)
  "Copy FILE from UBELIX's login node HOST (submit02...), and open it."
  (let* ((cache (expand-file-name "~/.cache/ubelix/"))
         (node (and (stringp host) (string-match "\\`submit0*\\([1-9]\\)\\b" host)
                    (match-string 1 host)))
         (local (and node (stringp file) (file-name-absolute-p file)
                     (expand-file-name (concat "." file) (concat cache "submit0" node))))
         (errors (generate-new-buffer " *ubelix-view*")))
    (if (not (and local (string-prefix-p cache local)
                  (member (downcase (or (file-name-extension file) ""))
                          anthe/vterm-hpc-view-extensions)))
        (message "UBELIX asked to show %S, not shown" file)
      (make-directory (file-name-directory local) t)
      (message "Copying %s from UBELIX..." (file-name-nondirectory file))
      (make-process
       :name "ubelix-view" :buffer errors :connection-type 'pipe
       ;; -s: the path as it is, spaces and all, not read by UBELIX's shell
       :command (list "rsync" "-ts" (format "ubelix%s:%s" node file) local)
       :sentinel
       (lambda (process _event)
         (unless (process-live-p process)
           (if (zerop (process-exit-status process))
               (progn (find-file-other-window local)
                      (message "%s, from UBELIX" (file-name-nondirectory file)))
             (message "Not copied from UBELIX: %s"
                      (with-current-buffer errors (string-trim (buffer-string)))))
           (kill-buffer errors)))))))

(add-to-list 'vterm-eval-cmds '("anthe/vterm-hpc-view" anthe/vterm-hpc-view))

(defun anthe/ubelix ()
  "Show the UBELIX vterm, attached to my tmux session there: made if missing,
attached again if left (`hpc', bash/.bash_functions)."
  (interactive)
  (let ((buffer (or (get-buffer "UBELIX") (get-buffer "UBELIX (left)"))))
    (if (and buffer (buffer-live-p buffer)
             (process-live-p (get-buffer-process buffer)))
        (progn
          (pop-to-buffer-same-window buffer)
          (unless anthe/vterm-hpc-attached
            (vterm-send-string "hpc")
            (vterm-send-return)))
      (with-current-buffer (vterm "UBELIX")
        (vterm-send-string "hpc")
        (vterm-send-return)))))

(map! :leader :desc "UBELIX (the hpc session)" "k h" #'anthe/ubelix)

;; tmux in a vterm (UBELIX's session): C-b, its prefix, goes to it in normal
;; state too, with the key after it (C-b d would else be evil's delete)
(defun anthe/vterm-tmux-prefix ()
  "Send C-b and the next key to the terminal, whatever evil's state."
  (interactive)
  (vterm-send-key "b" nil nil t)
  (let ((key (read-key "C-b ")))
    (cond ((memq key '(up down left right))
           (vterm-send-key (format "<%s>" key)))
          ((and (characterp key) (< key 32))     ; C-something
           (vterm-send-key (char-to-string (+ key 96)) nil nil t))
          ((characterp key)
           (vterm-send-string (char-to-string key))))))

(evil-define-key '(normal visual motion) vterm-mode-map
  (kbd "C-b") #'anthe/vterm-tmux-prefix)

;; C-z, from normal state, gives the keys to the terminal again: UBELIX's
;; or Neovim's, or any vterm's (insert state's C-z still goes to its shell)
(evil-define-key '(normal visual motion) vterm-mode-map
  (kbd "C-z") #'anthe/vterm-passthrough-toggle)

;; C-' too, from any state: on the home row, and no shell's key
(evil-define-key '(normal visual motion insert emacs) vterm-mode-map
  (kbd "C-'") #'anthe/vterm-passthrough-toggle)

(evil-define-key '(normal visual motion insert) vterm-mode-map
  (kbd "C-S-v") #'vterm-yank)

(defun multi-vterm-execute-region-or-current-line ()
  "Insert text of current line in multi-vterm and execute."
  (interactive)
  (require 'multi-vterm)
  (eval-when-compile (require 'subr-x))
  (let ((command (if (region-active-p)
                     (string-trim (buffer-substring
                                   (save-excursion (region-beginning))
                                   (save-excursion (region-end))))
                   (string-trim (buffer-substring (save-excursion
                                                    (beginning-of-line)
                                                    (point))
                                                  (save-excursion
                                                    (end-of-line)
                                                    (point)))))))
    (let* ((buf (current-buffer))
           (buffer-name (buffer-name buf))
           (vterm-buffer-name (concat "*multi-vterm-" buffer-name "*")))
      (unless (get-buffer vterm-buffer-name)
        (multi-vterm)
        (rename-buffer vterm-buffer-name))
      (display-buffer vterm-buffer-name t)
      (switch-to-buffer-other-window vterm-buffer-name)
      (let ((vterm-buffer (get-buffer vterm-buffer-name)))
        (with-current-buffer vterm-buffer
          (vterm-send-string command)
          (vterm-send-return)))
      (switch-to-buffer-other-window buf)
      )))
;;                                         ; Keybindings
;; (map! :leader
;;       :desc "Switch to shell buffer" "b t" #'switch-to-shell-buffer
;;       :desc "New vterm (multi-vterm)" "v" #'multi-vterm
;;       :desc "Next shell buffer" "t n" #'my-next-shell-buffer
;;       :desc "Previous shell buffer" "t p" #'my-previous-shell-buffer)

(defvar my-shell-buffer-list nil
  "List of current shell-like buffers.")

(defun my-shell-buffer-p (buffer)
  "Return t if BUFFER is a shell-like buffer."
  (with-current-buffer buffer
    (and (not (derived-mode-p 'anthe-sysmon-mode))
         (or (derived-mode-p 'shell-mode)
             (derived-mode-p 'term-mode)
             (derived-mode-p 'vterm-mode)
             (derived-mode-p 'eshell-mode)
             (derived-mode-p 'comint-mode)))))

(defun my-update-shell-buffer-list ()
  "Update the list of shell-like buffers."
  (setq my-shell-buffer-list
        (seq-filter #'my-shell-buffer-p (buffer-list))))

(defun switch-to-shell-buffer ()
  "Switch to a shell-like buffer using minibuffer completion."
  (interactive)
  (my-update-shell-buffer-list)
  (let* ((buffer-names (mapcar #'buffer-name my-shell-buffer-list))
         (selected-buffer (completing-read "Switch to shell: " buffer-names nil t)))
    (when selected-buffer
      (switch-to-buffer selected-buffer))))

(defun my-cycle-shell-buffer (direction)
  "Cycle to the next or previous shell buffer.
DIRECTION should be 1 for next, -1 for previous."
  (my-update-shell-buffer-list)
  (when my-shell-buffer-list
    (let* ((current (current-buffer))
           (pos (seq-position my-shell-buffer-list current))
           (next-pos (mod (+ (or pos -1) direction) (length my-shell-buffer-list))))
      (switch-to-buffer (nth next-pos my-shell-buffer-list)))))

(defun my-next-shell-buffer ()
  "Switch to the next shell buffer."
  (interactive)
  (my-cycle-shell-buffer 1))

(defun my-previous-shell-buffer ()
  "Switch to the previous shell buffer."
  (interactive)
  (my-cycle-shell-buffer -1))

;; (defun switch-to-shell-buffer ()
;;   "Switch to a shell-like buffer using minibuffer completion."
;;   (interactive)
;;   (let* ((shell-buffers (--filter (with-current-buffer it
;;                                     (or (derived-mode-p 'shell-mode)
;;                                         (derived-mode-p 'term-mode)
;;                                         (derived-mode-p 'vterm-mode)
;;                                         (derived-mode-p 'eshell-mode)
;;                                         (derived-mode-p 'comint-mode)))
;;                                   (buffer-list)))
;;          (buffer-names (mapcar #'buffer-name shell-buffers))
;;          (selected-buffer (completing-read "Switch to shell: " buffer-names nil t)))
;;     (when selected-buffer
;;       (switch-to-buffer selected-buffer))))

(define-key vterm-mode-map (kbd "M-1") '+workspace/switch-to-0)
(define-key vterm-mode-map (kbd "M-2") '+workspace/switch-to-1)
(define-key vterm-mode-map (kbd "M-3") '+workspace/switch-to-2)
(define-key vterm-mode-map (kbd "M-4") '+workspace/switch-to-3)
(define-key vterm-mode-map (kbd "M-5") '+workspace/switch-to-4)
;; Also while UBELIX or Neovim takes M-1...M-9, after C-z
(dotimes (i 9)
  (define-key vterm-mode-map (kbd (format "C-M-%d" (1+ i)))
              (intern (format "+workspace/switch-to-%d" i))))
(define-key vterm-mode-map (kbd "M-`") 'popper-cycle)
(define-key vterm-mode-map (kbd "M-~") 'anthe/popper-cycle-back)


(defun anthe/multi-vterm-popup ()
  "Open a new multi-vterm terminal in the popper popup.
`multi-vterm' shows it with `switch-to-buffer', in the current window,
which bypasses popper. `pop-to-buffer' goes through `display-buffer'."
  (interactive)
  (let ((buffer (multi-vterm-get-buffer)))
    (setq multi-vterm-buffer-list (nconc multi-vterm-buffer-list (list buffer)))
    (with-current-buffer buffer
      (multi-vterm-internal))
    (pop-to-buffer buffer)))

(map! :leader
      :desc "New vterm popup (multi-vterm)" "v v" #'anthe/multi-vterm-popup
      :desc "Next vterm (multi-vterm)" "v n" #'multi-vterm-next
      :desc "Previous vterm (multi-vterm)" "v p" #'multi-vterm-prev
      :desc "Execute region of line in vterm" "v r" #'multi-vterm-execute-region-or-current-line
      :desc "Next shell buffer" "t n" #'my-next-shell-buffer
      :desc "Previous shell buffer" "t p" #'my-previous-shell-buffer
      :desc "Switch to shell buffer" ">" #'switch-to-shell-buffer)

(provide 'anthe-vterm)
;;; anthe-vterm.el ends here
