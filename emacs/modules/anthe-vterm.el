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

;; Neovim in a vterm: its keys go to it, not to evil. Neovim tells us when
;; it starts and exits (nvim/lua/config/autocmds.lua, through vterm's
;; \e]51;E sequence); meanwhile the buffer is in Emacs state, where every
;; key, Escape too, goes to the terminal. C-z gives the keys back to evil
;; (to scroll or copy, say), `i' then types in Neovim again; M-SPC is the
;; leader meanwhile.
;; Every key, also those vterm keeps for Emacs (`vterm-keymap-exceptions':
;; C-u, C-g, C-h, C-l, C-y, C-c, C-x, M-x...): the other side wants them
;; (evil's scroll, Neovim's windows, its Emacs's C-x and C-g). M-SPC : is
;; this Emacs's M-x meanwhile.  M-1...M-9 too, the workspaces on the other
;; side: C-M-1...C-M-9 switch this Emacs's (below), or M-SPC TAB.
(defvar anthe/vterm-raw-mode-map
  (let ((map (make-sparse-keymap)))
    (dolist (key vterm-keymap-exceptions)
      (define-key map (kbd key) #'vterm--self-insert))
    (dotimes (i 9)
      (define-key map (kbd (format "M-%d" (1+ i))) #'vterm--self-insert-meta))
    map)
  "The keys `anthe/vterm-raw-mode' sends to the terminal.")

(define-minor-mode anthe/vterm-raw-mode
  "Send to the terminal the keys vterm keeps for Emacs."
  :keymap anthe/vterm-raw-mode-map)

(defun anthe/vterm-raw (on)
  "Send every key to the terminal when ON is \"on\", give them back to evil else."
  (anthe/vterm-raw-mode (if (equal on "on") 1 -1))
  (when (bound-and-true-p evil-local-mode)
    (if (equal on "on")
        (evil-emacs-state)
      (evil-insert-state))))

(add-to-list 'vterm-eval-cmds '("anthe/vterm-raw" anthe/vterm-raw))

;; UBELIX's tmux session (bin/hpc-session, on the hpc branch) in a vterm:
;; when it attaches, it tells us as Neovim does. The buffer is then UBELIX,
;; in Emacs state: every key goes there, to its Emacs or Neovim. M-SPC is
;; the leader meanwhile, C-z gives the keys back to evil. Detached, or the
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
;; Also while UBELIX or Neovim takes M-1...M-9 (`anthe/vterm-raw-mode')
(dotimes (i 9)
  (define-key vterm-mode-map (kbd (format "C-M-%d" (1+ i)))
              (intern (format "+workspace/switch-to-%d" i))))
(define-key vterm-mode-map (kbd "M-`") 'popper-cycle)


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
