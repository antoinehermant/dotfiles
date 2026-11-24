;;; anthe-python.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2026 anthe
;;
;; Author: anthe <anthe@inspiron>
;; Maintainer: anthe <anthe@inspiron>
;; Created: February 15, 2026
;; Modified: February 15, 2026
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/anthe-python
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:

(with-eval-after-load 'package
  (add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/")))

(add-to-list 'load-path "~/.config/emacs/.local/straight/repos/elpy/")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/jupyter/")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/emacs-web-server/")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/emacs-websocket/")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/python-mode/")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/virtualenv.el/")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/pipenv.el/")
;; elpy is in packages.el
;; (straight-use-package 'jupyter)
;; (use-package! python-mode)
;; (straight-use-package 'virtualenv)
;; (straight-use-package 'pipenv)

(add-to-list 'load-path "~/.config/emacs/.local/elpa/python-environment-20150310.853/")
(add-to-list 'load-path "~/.config/emacs/.local/elpa/ctable-20210128.629/")
(add-to-list 'load-path "~/.config/emacs/.local/elpa/deferred-20170901.1330/")
(add-to-list 'load-path "~/.config/emacs/.local/elpa/concurrent-20170601.435/")
(add-to-list 'load-path "~/.config/emacs/.local/elpa/epc-20140610.534/")
(add-to-list 'load-path "~/.config/emacs/.local/elpa/jedi-core-20250602.2109/")
(add-to-list 'load-path "~/.config/emacs/.local/elpa/company-jedi-20200324.25/")
(add-to-list 'load-path "~/.config/emacs/.local/straight/repos/pyenv-mode/")
(add-to-list 'load-path "~/.config/emacs/.local/straight/repos/jupyter/")
(use-package! company-jedi
  :commands company-jedi)
;; In Python only, after the language's own completion
(set-company-backend! '(python-mode python-ts-mode) 'company-capf 'company-jedi)

(use-package! elpy
  :after python-mode
  :config
  (elpy-enable))

;; (setq jedi:complete-on-dot 't)
;; python (with pyvenv and eshell, from Doom) loads with the first Python buffer
;; (require 'conda)
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/conda.el")
;; (add-to-list 'load-path "~/.config/emacs/.local/straight/repos/pythonic")
;; (use-package! conda)

(use-package python
  :defer t
  ;; :hook (python-mode . lsp-deferred)
  :custom
  (python-indent-offset 4)
  (python-shell-interpreter "python3"))

(defun python-shell-send-region-or-current-line ()
  "Send the current region or line to the Python shell and execute."
  (interactive)
  (let* ((region-active (region-active-p))
         (start (if (region-active-p)
                    (region-beginning)
                  (line-beginning-position)))
         (end (if (region-active-p)
                  (region-end)
                (line-end-position))))
    (python-shell-send-region start end)
    ;; (deactivate-mark)  ; Quit visual mode
    (unless region-active
      (forward-line 1))
    (back-to-indentation)))

;; (use-package pyvenv
;;   :config
;;   (pyvenv-mode 1))

;; (use-package! jupyter)
;; (setq jupyter-repl-echo-eval-p t)

(add-hook 'python-mode-hook 'code-cells-mode)

(add-hook 'python-mode-hook 'flymake-mode)

(defun my-run-cell-and-forward-cell ()
  "Run current cell in shell buffer, move to next cell and center."
  (interactive)
  (call-interactively #'code-cells-eval)
  ;; (call-interactively #'code-cells-forward-cell)
  ;; (evil-scroll-line-to-center nil)
  )

(defun anthe/jupyter-run-repl ()
  "Run `jupyter-run-repl', activating the jupyter package on first use."
  (interactive)
  (unless (fboundp 'jupyter-run-repl)
    (straight-use-package 'jupyter)
    (require 'jupyter-repl))
  (call-interactively #'jupyter-run-repl))

(defun anthe/python-only (command)
  "Return COMMAND as a binding only active in Python or code cells buffers.
A `:leader' binding ignores `:map' and is global, so the mode is checked instead."
  `(menu-item "" ,command
    :filter ,(lambda (cmd) (when (or (derived-mode-p 'python-base-mode)
                                     (bound-and-true-p code-cells-mode))
                             cmd))))

(add-to-list 'auto-mode-alist '("\\.py\\'" . python-mode))

(defun anthe/python-shell-exit-sentinel (process _event)
  "Close the window and kill the buffer of a Python shell that exited.
Only on `exit' (`exit()' or EOF): `python-shell-restart' kills the process
with a signal and reuses the buffer."
  (when (and (eq (process-status process) 'exit)
             (buffer-live-p (process-buffer process)))
    (let ((buffer (process-buffer process)))
      (dolist (window (get-buffer-window-list buffer nil t))
        (quit-window nil window))
      (anthe/kill-buffer-for-good buffer))))

(defun anthe/python-shell-kill-on-exit ()
  "Kill the Python shell buffer when its process exits, like vterm."
  (when-let ((process (get-buffer-process (current-buffer))))
    (add-function :after (process-sentinel process)
                  #'anthe/python-shell-exit-sentinel)))

(add-hook 'inferior-python-mode-hook #'anthe/python-shell-kill-on-exit)

;; Keybindings
(map! :leader
      ;; Start a REPL from anywhere
      :desc "Activate conda env" "r a" #'pyvenv-activate
      :desc "Run python" "r p" #'run-python
      :desc "Jupyter run REPL" "r J" #'anthe/jupyter-run-repl
      ;; Only in Python buffers
      :desc "Forward to next cell" "]" (anthe/python-only #'code-cells-forward-cell)
      :desc "Backward to previous cell" "[" (anthe/python-only #'code-cells-backward-cell)
      :desc "Run region or line in Python shell" "r j" (anthe/python-only #'python-shell-send-region-or-current-line)
      :desc "Run buffer in Python shell" "r b" (anthe/python-only #'python-shell-send-buffer)
      :desc "Run current cell in Python shell" "r ]" (anthe/python-only #'my-run-cell-and-forward-cell)
      :desc "Restart Python shell" "r r" (anthe/python-only #'python-shell-restart))

(provide 'anthe-python)
;;; anthe-python.el ends here
