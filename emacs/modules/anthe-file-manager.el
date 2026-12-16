;;; anthe-file-manager.el --- Description -*- lexical-binding: t; -*-
;;
;; Copyright (C) 2026 anthe
;;
;; Author: anthe <anthe@inspiron>
;; Maintainer: anthe <anthe@inspiron>
;; Created: February 15, 2026
;; Modified: February 15, 2026
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/anthe-file-manager
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:

;; (setq ibuffer-formats
;;         '((mark modified read-only locked " "
;;                 (name 40 40 :left :elide)
;;                 " "
;;                 (size 7 -1 :right)
;;                 " "
;;                 (mode 12 12 :left :elide)
;;                 " "
;;                 (vc-status 9 :left)
;;                 " " filename-and-process)
;;         (mark " "
;;                 (name 10 -1)
;;                 " " filename)))

(require 'dirvish)

(setq dired-kill-when-opening-new-dired-buffer t)
(setq dired-omit-extensions '(".o" ".bin" ".lbin" ".so" ".a" ".ln" ".blg" ".bbl" ".elc" ".lof" ".glo" ".idx" ".lot" ".svn/" ".hg/" ".git/" ".bzr/" "CVS/" "_darcs/" "_MTN/" ".fmt" ".tfm" ".class" ".fas" ".lib" ".mem" ".x86f" ".sparcf" ".dfsl" ".pfsl" ".d64fsl" ".p64fsl" ".lx64fsl" ".lx32fsl" ".dx64fsl" ".dx32fsl" ".fx64fsl" ".fx32fsl" ".sx64fsl" ".sx32fsl" ".wx64fsl" ".wx32fsl" ".fasl" ".ufsl" ".fsl" ".dxl" ".lo" ".la" ".gmo" ".mo" ".toc" ".aux" ".cp" ".fn" ".ky" ".pg" ".tp" ".vr" ".cps" ".fns" ".kys" ".pgs" ".tps" ".vrs" ".pyc" ".pyo" ".idx" ".lof" ".lot" ".glo" ".blg" ".bbl" ".cp" ".cps" ".fn" ".fns" ".ky" ".kys" ".pg" ".pgs" ".tp" ".tps" ".vr" ".vrs"))

(setq dirvish-preview-disabled-exts '("bin" "exe" "gpg" "elc" "eln" "xcf" "ncap2.temp" "pid*" "odp" "svg"))

(defvar anthe/nc-preview '("ncdump" "-h")
  "The command, the file to append, describing a NetCDF or HDF5 file in
previews: dirvish's and consult's.  Set by the two commands below.")

(defun my-dirvish-cdo-preview ()
  (interactive)
  (setq anthe/nc-preview '("cdo" "-sinfon"))
  (dirvish-define-preview nc (file ext)
    "Preview netcdf and hdf5 files info with cdo sinfon
   Require: `cdo' (executable)"
    :require ("cdo")
    (cond ((member ext '("nc" "h5" "nc~")) `(shell . ("cdo" "-sinfon" ,file))))))

(defun my-dirvish-ncdump-preview ()
  (interactive)
  (setq anthe/nc-preview '("ncdump" "-h"))
  (dirvish-define-preview nc (file ext)
    "Preview netcdf and hdf5 files info with ncdump -h
   Require: `ncdump' (executable)"
    :require ("ncdump")
    (cond ((member ext '("nc" "h5" "nc~")) `(shell . ("ncdump" "-h" ,file))))))

(my-dirvish-ncdump-preview) ;; ncdump by default

(add-to-list 'dirvish-preview-dispatchers 'nc)

;; Consult's previews (SPC ., SPC f f, recent files...) describe them the same
;; way, rather than read them (gigabytes): a buffer of ncdump's or cdo's text
(defvar anthe/nc-preview-regexp "\\.\\(?:nc~?\\|h5\\)\\'"
  "The files previewed by `anthe/nc-preview'.")

(defun anthe/nc-preview-buffer (file)
  "A buffer describing FILE, by `anthe/nc-preview', for a preview."
  (with-current-buffer (generate-new-buffer (format "NetCDF: %s" (file-name-nondirectory file)))
    (let ((default-directory (file-name-directory file)))
      ;; A file system slow to answer doesn't hold the selection long
      (apply #'call-process "timeout" nil t nil "5"
             (append anthe/nc-preview (list (expand-file-name file)))))
    (goto-char (point-min))
    (special-mode)
    (current-buffer)))

(define-advice consult--find-file-temporarily (:around (fn name) anthe-nc)
  "Preview a NetCDF or HDF5 file NAME by its description, not by visiting it."
  (if (and (string-match-p anthe/nc-preview-regexp name) (not (file-remote-p name)))
      (anthe/nc-preview-buffer name)
    (funcall fn name)))

;; Opened (RET, find-file), one asks: ncdump's or cdo's description in its
;; buffer, or ncview.  The file itself is never read (gigabytes).  In the
;; buffer, d, c and v do the same.
(defun anthe/nc--file-handler (operation &rest args)
  "Visit a NetCDF file without reading it: OPERATION on ARGS, the others as usual."
  (if (and (eq operation 'insert-file-contents) (nth 1 args))
      (let ((file (expand-file-name (car args))))
        (setq buffer-file-name file)
        (set-visited-file-modtime)
        (set-buffer-modified-p nil)
        (list file 0))
    (let ((inhibit-file-name-handlers
           (cons #'anthe/nc--file-handler
                 (and (eq inhibit-file-name-operation operation) inhibit-file-name-handlers)))
          (inhibit-file-name-operation operation))
      (apply operation args))))

(add-to-list 'file-name-handler-alist (cons anthe/nc-preview-regexp #'anthe/nc--file-handler))

(define-advice abort-if-file-too-large (:around (fn size op-type filename &rest args) anthe-nc)
  "Not for a NetCDF file, which isn't read."
  (unless (and filename (string-match-p anthe/nc-preview-regexp filename))
    (apply fn size op-type filename args)))

(defun anthe/nc-describe (command)
  "Show in this buffer the description of its file by COMMAND (a list)."
  (let ((inhibit-read-only t))
    (erase-buffer)
    (message "%s..." (string-join command " "))
    (apply #'call-process (car command) nil t nil
           (append (cdr command) (list buffer-file-name)))
    (goto-char (point-min))
    (set-buffer-modified-p nil)
    (setq mode-name (format "NetCDF[%s]" (car command)))
    (force-mode-line-update)
    (message nil)))

(defun anthe/nc-ncdump ()
  "The header of this NetCDF file, by ncdump -h."
  (interactive)
  (anthe/nc-describe '("ncdump" "-h")))

(defun anthe/nc-cdo ()
  "The description of this NetCDF file, by cdo sinfon."
  (interactive)
  (anthe/nc-describe '("cdo" "-sinfon")))

(defun anthe/nc-ncview ()
  "Open this NetCDF file in ncview; its buffer closes if it shows nothing yet."
  (interactive)
  (require 'openwith)
  (openwith-open-unix "ncview" (list buffer-file-name))
  (when (= (buffer-size) 0)
    (let ((buffer (current-buffer)))
      ;; After find-file has shown it
      (run-at-time 0 nil (lambda () (when (buffer-live-p buffer) (kill-buffer buffer)))))))

(defun anthe/nc-ask ()
  "Ask how to show this buffer's NetCDF file, and do it."
  (pcase (car (read-multiple-choice
               (format "%s: " (file-name-nondirectory buffer-file-name))
               '((?d "ncdump -h" "The header, by ncdump -h")
                 (?c "cdo sinfon" "The description, by cdo sinfon")
                 (?v "ncview" "Open it in ncview"))))
    (?d (anthe/nc-ncdump))
    (?c (anthe/nc-cdo))
    (?v (anthe/nc-ncview))))

(define-derived-mode anthe-nc-mode special-mode "NetCDF"
  "A NetCDF or HDF5 file: d its header (ncdump -h), c its description
(cdo sinfon), v ncview.  Opened, it asks which."
  (when (and buffer-file-name (not (active-minibuffer-window)))
    (anthe/nc-ask)))

(add-to-list 'auto-mode-alist (cons anthe/nc-preview-regexp #'anthe-nc-mode))

;; Opened again, its buffer already there: asked again, so ncview can come
;; beside the header shown, or the header be cdo's
(define-advice find-file-noselect (:around (fn filename &rest args) anthe-nc)
  "FN on FILENAME and ARGS; a NetCDF file already visited asks again."
  (let ((buffer (and (stringp filename)
                     (string-match-p anthe/nc-preview-regexp filename)
                     (not (active-minibuffer-window))
                     (get-file-buffer filename))))
    (if (not (and buffer (with-current-buffer buffer (derived-mode-p 'anthe-nc-mode))))
        (apply fn filename args)
      (with-current-buffer buffer (anthe/nc-ask))
      buffer)))

(evil-define-key* 'normal anthe-nc-mode-map
  "d" #'anthe/nc-ncdump
  "c" #'anthe/nc-cdo
  "v" #'anthe/nc-ncview)

(setq dired-kill-when-opening-new-dired-buffer t)

;; Dirvish draws its own line, in `dirvish-hl-line'.  On Emacs 31, Doom has
;; hl-line highlight the selected window only, which redisplay draws in the
;; plain `hl-line' face over any other overlay: it hid dirvish's.
(setq global-hl-line-modes (remq 'dired-mode global-hl-line-modes))

;; (load "~/.config/emacs/.local/dired-x.el")

(dired-async-mode)


(provide 'anthe-file-manager)
;;; anthe-file-manager.el ends here
