;;; anthe-evil.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2026 anthe
;;
;; Author: anthe <anthe@inspiron>
;; Maintainer: anthe <anthe@inspiron>
;; Created: February 15, 2026
;; Modified: February 15, 2026
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/anthe-evil
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:

(define-key evil-normal-state-map (kbd "C-d")
            (lambda () (interactive) (evil-scroll-down 0.5) (evil-scroll-line-to-center nil)))
(define-key evil-normal-state-map (kbd "C-u")
            (lambda () (interactive) (evil-scroll-up 0.5) (evil-scroll-line-to-center nil)))

(map! :leader
      :desc "Evil v split and follow" "w v" #'+evil/window-vsplit-and-follow
      :desc "Evil h split and follow" "w s" #'+evil/window-split-and-follow)
;; (define-key evil-normal-state-map "j" 'evil-next-visual-line)
;; (define-key evil-normal-state-map "k" 'evil-previous-visual-line)

;; In a terminal (UBELIX's Emacs, in tmux, in the laptop's vterm), the
;; cursor's shape follows evil's states too: box, bar or underline, told
;; to the terminal (DECSCUSR), which the laptop's vterm then shows
;; (anthe-vterm.el)
(defvar anthe/tty-cursor nil
  "The cursor last told to the terminal.")

(defun anthe/tty-cursor-h ()
  "Tell the terminal the cursor's shape, when it changed."
  (unless (display-graphic-p)
    (let* ((type (buffer-local-value 'cursor-type (window-buffer)))
           (code (pcase (if (consp type) (car type) type)
                   ('bar "\e[6 q") ('hbar "\e[4 q") (_ "\e[2 q"))))
      (unless (equal code anthe/tty-cursor)
        (setq anthe/tty-cursor code)
        (send-string-to-terminal code)))))

(add-hook 'post-command-hook #'anthe/tty-cursor-h)
;; What is yanked or killed there goes to the terminal's clipboard too (OSC
;; 52): through tmux (set-clipboard on) to the laptop's vterm, which puts it
;; in the kill ring and the clipboard (anthe-vterm.el).  Told, not asked:
;; tmux doesn't answer Emacs's question
(setq xterm-extra-capabilities '(setSelection))
;; Set too late when the terminal was set up first (Emacs 31 started in tmux,
;; on 2026-12-08): xterm's selection then never sent.  On each terminal, and
;; this one now
(defun anthe/tty-set-selection-h ()
  (unless (display-graphic-p)
    (set-terminal-parameter nil 'xterm--set-selection t)))
(add-hook 'tty-setup-hook #'anthe/tty-set-selection-h)
(anthe/tty-set-selection-h)
;; Back to the terminal's own on leaving
(add-hook 'kill-emacs-hook
          (lambda () (unless (display-graphic-p) (send-string-to-terminal "\e[0 q"))))

(provide 'anthe-evil)
;;; anthe-evil.el ends here
