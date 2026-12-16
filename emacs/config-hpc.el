;;; machine-specific.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2025 anthe
;;
;; Author: anthe
;; Maintainer: anthe
;; Created: January 18, 2025
;; Modified: January 18, 2025
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/machine-specific
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:


(add-to-list 'load-path "~/.config/emacs/.local/")

(add-to-list 'load-path "~/.dotfiles/emacs/")
(require 'config-core)

(add-to-list 'load-path "~/.dotfiles/emacs/modules")
(require 'anthe-consult)
(require 'anthe-dap)
(require 'anthe-evil)
(require 'anthe-file-manager)
(require 'anthe-lsp)
(setenv "NCVIEWBASE" "/storage/homefs/ah23k256/software/configs/ncmaps/ncmaps")
(add-to-list 'load-path "~/.config/emacs/.local/straight/repos/openwith/")
(require 'anthe-modeline)
(require 'anthe-openwith)
;; (require 'anthe-org)
(require 'anthe-pdf)
(require 'anthe-popper)
(require 'anthe-python)
(require 'anthe-vterm)

;; The theme is the laptop's, anthe-night-owl (config-core.el)
(set-face-attribute 'default nil :height 126)
;;(add-to-list 'load-path "~/software/emacs-libvterm")

(setq exec-path (append exec-path '("/software.9/software/CMake/3.26.3-GCCcore-12.3.0/bin")))

;; ;; Force the correct LD_LIBRARY_PATH for pyright
;; (setenv "LD_LIBRARY_PATH"
;;         (concat
;;          "/software.9/software/ICU/73.2-GCCcore-12.3.0/lib:"
;;          (getenv "LD_LIBRARY_PATH")))


;; openwith ncview is already in the config.el but this is in case ncview is not loaded on ubelix
;; (use-package! openwith
;;   :config
;;   (setq openwith-associations '(("\\.nc\\'" "/software.9/software/ncview/2.1.8-gompi-2023a/bin/ncview" (file))))
;;   (openwith-mode t))

;; (defun open-ncview (file)
;;   "Open FILE with ncview."
;;   (interactive "fOpen .nc file: ")
;;   (when (y-or-n-p (format "Open '%s' with ncview?" file))
;;     (let ((original-buffer (current-buffer)))  ;; Save the current buffer
;;       (start-process "/software.9/software/ncview/2.1.8-gompi-2023a/bin/ncview" nil "/software.9/software/ncview/2.1.8-gompi-2023a/bin/ncview" file)  ;; Open with ncview
;;       (kill-buffer original-buffer)                ;; Kill the current buffer
;;       ;; Switch back to the original buffer
;;       (switch-to-buffer original-buffer))))

;; (add-hook 'find-file-hook 'my-find-file-hook)
;; Add this to make sure that sub shell initialises properly with .bashrc (-i flag)
;; XXX: no idea why but this completely made my emacs laggy for longer files like in python for example
;; (setq shell-command-switch "-ic")

;; Add the nerd fonts
;;
(setq nerd-icons-font-family "NerdFontsSymbols ")
(setq nerd-icons-font-names '("~/.fonts/NerdFontsSymbols/SymbolsNerdFont-Regular.ttf"))
(setq doom-font (font-spec :family "Ubuntu Sans Mono" :height 109 :path "~/.fonts/UbuntuSansMono/UbuntuSansMono-Regular-BF65bb038c1183a.otf"))
;; ;; default transparency does not work on ubelix but this one does

(defvar my-transparency-value 85
  "Defines a variable for transparency")

(defun toggle-frame-transparency ()
  "Toggle transparency of Emacs frame."
  (interactive)
  (let ((alpha (frame-parameter nil 'alpha)))
    (set-frame-parameter
     nil 'alpha
     (if (eql (cond ((numberp alpha) alpha)
                    ((numberp (cdr alpha)) (cdr alpha))
                    ;; Also handle undocumented (<active> <inactive>) form.
                    ((numberp (cadr alpha)) (cadr alpha)))
              100)
         '(90 . 90) '(100 . 100)))))
(toggle-frame-transparency)
(toggle-frame-transparency)

;; (setq conda-anaconda-home "/storage/workspaces/climate_charibdis/climate_ism/Software/miniconda")
(setq pyvenv-default-virtual-env-name "/storage/workspaces/climate_charibdis/climate_ism/Software/miniconda/envs/")
(setq pyvenv-virtual-env-name "fast")
(pyvenv-activate "/storage/workspaces/climate_charibdis/climate_ism/Software/miniconda/envs/fast")

(when (memq window-system '(mac ns x))
  (exec-path-from-shell-initialize))

(setq popper-window-height (floor (* (frame-height) 0.3)))
;; (add-hook 'window-setup-hook #'toggle-frame-maximized)

(require 'anthe-slurm)

;; Claude in agent-shell (SPC o c), its adapter run with Node 22
(require 'anthe-agents)
(setq agent-shell-anthropic-claude-acp-command
      (list (expand-file-name "~/.dotfiles/bin/claude-agent-acp-hpc")))

;; (remove-hook 'python-mode-hook 'eglot-ensure)

;; (add-to-list 'eglot-server-programs
;;              `(python-mode . ("/storage/workspaces/climate_charibdis/climate_ism/Software/miniconda/bin/pyright-langserver")))
;; (setq eglot-server-programs
;;       `((python-mode . ("~/software/pyright-wrapper"))))

;; Lauching LSP is slow there, so we don't start it on python-mode
(remove-hook 'python-mode-hook #'lsp-deferred)
(remove-hook 'python-mode-local-vars-hook #'lsp!)

;; The conda Emacs starts without the modules' libraries, which clash with
;; conda's (emc in ~/.bashrc): the programs it starts get them back, as
;; ncview needs netCDF's (HDF5, udunits...), and vterm's shells their modules'
(when-let ((libraries (getenv "MODULES_LD_LIBRARY_PATH")))
  (setenv "LD_LIBRARY_PATH" libraries))

;; Emacs keeps the X display of the SSH connection it was started from, gone
;; once that connection is: ncview (openwith) takes the one of the latest,
;; which tmux keeps, as the shells at each prompt (bash/.bash_hpc)
(defun anthe/hpc-display-update (&rest _)
  "Set DISPLAY to the one of the latest SSH connection to the tmux session."
  (when (getenv "TMUX")
    (let ((line (car (ignore-errors (process-lines "tmux" "show-environment" "DISPLAY")))))
      (when (and line (string-match "\\`DISPLAY=\\(.+\\)" line))
        (setenv "DISPLAY" (match-string 1 line))))))

(advice-add 'openwith-open-unix :before #'anthe/hpc-display-update)

;; In the terminal, p pastes the laptop's clipboard, as the GUI Emacs does:
;; read through the latest SSH connection's X forwarding (xsel, 0.2 s).  The
;; other way, the yanks reach the laptop by OSC 52 (anthe-evil.el).
(defvar anthe/hpc-clipboard--last nil
  "The laptop's clipboard as last read, not to be yanked again as new.")

(defun anthe/hpc-clipboard-paste ()
  "The laptop's clipboard if new: not read before, nor killed here."
  (if (display-graphic-p)
      (gui-selection-value)
    (anthe/hpc-display-update)
    (let ((text (with-temp-buffer
                  (when (eq 0 (ignore-errors
                                (call-process "timeout" nil '(t nil) nil
                                              "1" "xsel" "--output" "--clipboard")))
                    (buffer-string)))))
      (unless (or (null text) (string-empty-p text)
                  (equal text anthe/hpc-clipboard--last)
                  (equal text (car kill-ring)))
        (setq anthe/hpc-clipboard--last text)))))

(setq interprogram-paste-function #'anthe/hpc-clipboard-paste)

;; In the terminal, an image, a PDF or a video opened (find-file, dirvish's
;; RET...) is shown by the laptop's Emacs, beside the terminal: it copies it
;; (anthe-vterm.el, on main).  Asked through tmux, by vterm's \e]51;E.
(defvar anthe/hpc-view-regexp
  (concat "\\.\\(?:png\\|jpe?g\\|gif\\|svg\\|webp\\|bmp\\|tiff?\\|eps\\|pdf"
          "\\|mp4\\|m4v\\|mkv\\|webm\\|mov\\|avi\\|mpe?g\\|ogv"
          "\\|mp3\\|wav\\|flac\\|ogg\\)\\'")
  "The files the laptop shows, the terminal unable to.")

(defun anthe/hpc-view-p (file)
  "Non-nil if FILE is to be shown on the laptop: from the terminal in tmux."
  (and (not (display-graphic-p)) (getenv "TMUX")
       (stringp file) (not (file-remote-p file))
       (string-match-p anthe/hpc-view-regexp (downcase file))
       (file-regular-p file)))

(defun anthe/hpc-view (file)
  "Ask the laptop's Emacs to show FILE."
  (let ((call (format "anthe/vterm-hpc-view %s %s"
                      (prin1-to-string (system-name))
                      (prin1-to-string (expand-file-name file)))))
    ;; tmux passes it on as it is, its escapes doubled
    (send-string-to-terminal
     (concat "\ePtmux;"
             (string-replace "\e" "\e\e" (concat "\e]51;E" call "\e\\"))
             "\e\\"))
    (message "Shown on the laptop: %s" (file-name-nondirectory file))))

(defun anthe/hpc-view-a (fn file &rest args)
  "FN on FILE and ARGS, but a file the terminal can't show: to the laptop."
  (if (anthe/hpc-view-p file)
      (anthe/hpc-view file)
    (apply fn file args)))

(dolist (fn '(find-file find-file-other-window find-file-other-frame find-file-other-tab))
  (advice-add fn :around #'anthe/hpc-view-a))

(defun anthe/hpc-view-dirvish-h (file _find-fn)
  "Dirvish's RET on a file the terminal can't show: to the laptop, dirvish left open."
  (when (anthe/hpc-view-p file)
    (anthe/hpc-view file)
    t))

(add-hook 'dirvish-find-entry-hook #'anthe/hpc-view-dirvish-h)

(provide 'config-ubelix)
;;; config-ubelix.el ends here
