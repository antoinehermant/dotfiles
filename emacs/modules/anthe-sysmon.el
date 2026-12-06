;;; anthe-sysmon.el --- Read-only btop system monitor -*- lexical-binding: t; -*-
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Toggle a read-only btop (SPC k o m), displayed like any other buffer.
;;
;;  It runs in Alacritty, an EXWM buffer, not in vterm: btop redraws its whole
;;  screen each second, and vterm turned that into Emacs text and faces, on
;;  Emacs's one thread, with a garbage collection every few seconds while it
;;  showed.  Alacritty draws it outside Emacs, in the theme's colours and
;;  font, its background as see-through as the frames' (anthe-transparency.el),
;;  blurred by picom the same.  Its config is written again when the theme or
;;  the transparency changes, and Alacritty takes it at once.
;;
;;  The buffer name keeps it out of popper.  No key reaches btop: Emacs takes
;;  them all, q quits, SPC is the leader.
;;
;;; Code:

(defvar anthe-sysmon-buffer-name "*sysmon*"
  "Name of the system monitor buffer.")

(defconst anthe-sysmon--class "anthe-sysmon"
  "The X class of sysmon's Alacritty window.")

;; btop rewrites its config, so this is written out again at each start.  The
;; TTY theme uses the 16 terminal colors, which Alacritty takes from the theme.
(defvar anthe-sysmon-btop-config
  "color_theme = \"TTY\"
theme_background = False
truecolor = False
shown_boxes = \"cpu mem net proc\"
update_ms = 1000
"
  "Content of the config file for the btop instance run by sysmon.")

(defvar anthe/transparency)

(defun anthe-sysmon--file (name)
  (expand-file-name name doom-cache-dir))

(defun anthe-sysmon--alacritty-config (&rest _)
  "Write Alacritty's config: the theme's font, colours and transparency.
The 16 colours are vterm's: what btop showed in it."
  (cl-flet ((colour (face background)
              (let ((colour (if background (face-background face nil t) (face-foreground face nil t))))
                (if (and (stringp colour) (color-name-to-rgb colour))
                    (apply #'color-rgb-to-hex (append (color-name-to-rgb colour) '(2)))
                  "#808080"))))
    (let ((names '(black red green yellow blue magenta cyan white))
          (alpha (/ (- 100 (or (bound-and-true-p anthe/transparency) 0)) 100.0)))
      (with-temp-file (anthe-sysmon--file "sysmon-alacritty.toml")
        (insert (format "[window]\nopacity = %.2f\ndecorations = \"None\"\ndynamic_padding = true\n" alpha)
                "padding = { x = 6, y = 4 }\n\n"
                (format "[font]\nsize = %.1f\nnormal = { family = %S }\n\n"
                        (/ (face-attribute 'default :height nil t) 10.0)
                        (face-attribute 'default :family nil t))
                "[cursor]\nstyle = { shape = \"Beam\", blinking = \"Never\" }\nunfocused_hollow = false\n\n"
                (format "[colors.primary]\nbackground = %S\nforeground = %S\n\n"
                        (colour 'default t) (colour 'default nil))
                "[colors.normal]\n"
                (mapconcat (lambda (name)
                             (format "%s = %S\n" name (colour (intern (format "vterm-color-%s" name)) nil)))
                           names)
                "\n[colors.bright]\n"
                (mapconcat (lambda (name)
                             (format "%s = %S\n" name (colour (intern (format "vterm-color-%s" name)) t)))
                           names))))))

(with-eval-after-load 'vterm
  (anthe-sysmon--alacritty-config))
(add-hook 'doom-load-theme-hook #'anthe-sysmon--alacritty-config 90)
(with-eval-after-load 'anthe-transparency
  (advice-add 'anthe/transparency-set :after #'anthe-sysmon--alacritty-config))

;;; The buffer

(defvar anthe-sysmon-mode-map
  (let ((map (make-sparse-keymap)))
    (suppress-keymap map t)
    (define-key map "q" #'anthe-sysmon-quit)
    (define-key map (kbd "SPC") #'doom/leader)
    map)
  "Keymap of the sysmon buffer: nothing reaches btop.")

(define-minor-mode anthe-sysmon-mode
  "The read-only btop buffer: Emacs takes every key."
  :keymap anthe-sysmon-mode-map
  (when anthe-sysmon-mode
    (when (bound-and-true-p exwm-evil-mode) (exwm-evil-mode -1))
    ;; Every key to Emacs, none to the window
    (setq-local exwm-input-line-mode-passthrough t)
    ;; First in `minor-mode-map-alist', before exwm-evil's
    (when-let* ((entry (assq 'anthe-sysmon-mode minor-mode-map-alist)))
      (setq minor-mode-map-alist (cons entry (delq entry minor-mode-map-alist))))
    (when (fboundp 'evil-emacs-state) (evil-emacs-state))
    (setq-local kill-buffer-query-functions nil)
    (add-hook 'kill-buffer-hook #'anthe-sysmon--resume nil t)))

(defvar anthe-sysmon--window nil
  "The window to show sysmon in once its Alacritty window appears.")

(defvar exwm-class-name)
(declare-function exwm-workspace-rename-buffer "exwm-workspace")

(defun anthe-sysmon--exwm-buffer-p ()
  (equal (bound-and-true-p exwm-class-name) anthe-sysmon--class))

(defun anthe-sysmon--rename ()
  "Name sysmon's Alacritty buffer, after exwm-desktop.el named it."
  (when (anthe-sysmon--exwm-buffer-p)
    (exwm-workspace-rename-buffer anthe-sysmon-buffer-name)))

(defun anthe-sysmon--setup ()
  "Make sysmon's Alacritty buffer read-only, and show it where it was asked."
  (when (anthe-sysmon--exwm-buffer-p)
    (anthe-sysmon--rename)
    (anthe-sysmon-mode 1)
    (let ((buffer (current-buffer)) (window anthe-sysmon--window))
      (setq anthe-sysmon--window nil)
      (run-at-time 0 nil
                   (lambda ()
                     (when (and (window-live-p window) (buffer-live-p buffer)
                                (not (eq (window-buffer window) buffer)))
                       (let ((shown (get-buffer-window buffer t)))
                         (when shown (switch-to-prev-buffer shown)))
                       (set-window-buffer window buffer)
                       (select-window window)))))))

(with-eval-after-load 'exwm
  ;; After exwm-desktop.el's, which name buffers after the class and turn on exwm-evil
  (add-hook 'exwm-update-class-hook #'anthe-sysmon--rename 90)
  (add-hook 'exwm-update-title-hook #'anthe-sysmon--rename 90)
  (add-hook 'exwm-manage-finish-hook #'anthe-sysmon--setup 90))

(defvar anthe-sysmon--process nil
  "The Alacritty process.")

(defun anthe-sysmon--start ()
  "Start btop in Alacritty; its window becomes the sysmon buffer."
  (unless (executable-find "btop") (user-error "Sysmon: btop is not installed"))
  (unless (executable-find "alacritty") (user-error "Sysmon: alacritty is not installed"))
  (let ((config (anthe-sysmon--file "sysmon-btop.conf")))
    (write-region anthe-sysmon-btop-config nil config nil 'silent)
    (anthe-sysmon--alacritty-config)
    (setq anthe-sysmon--window (selected-window)
          anthe-sysmon--last-cpu nil
          anthe-sysmon--process
          (let ((default-directory "~/")
                ;; Points as Emacs's, at 96 dpi: Alacritty would scale by the
                ;; screen's own (the laptop's 162 dpi, the text 1.7 times larger)
                (process-environment (cons "WINIT_X11_SCALE_FACTOR=1" process-environment)))
            (make-process :name "sysmon" :noquery t :buffer nil
                          :command (list "alacritty"
                                         "--config-file" (anthe-sysmon--file "sysmon-alacritty.toml")
                                         "--class" anthe-sysmon--class "--title" "sysmon"
                                         "-e" "btop" "-c" config))))))

(defun anthe-sysmon--buffer ()
  "The sysmon buffer, or nil while Alacritty is still opening."
  (get-buffer anthe-sysmon-buffer-name))

;;; Paused while not shown

(defun anthe-sysmon--btop-pid ()
  "The process id of btop, Alacritty's child, or nil."
  (when (process-live-p anthe-sysmon--process)
    (let ((pid (process-id anthe-sysmon--process)))
      (seq-some (lambda (child)
                  (let ((child (string-to-number child)))
                    (and (equal (ignore-errors
                                  (string-trim (with-temp-buffer
                                                 (insert-file-contents (format "/proc/%d/comm" child))
                                                 (buffer-string))))
                                "btop")
                         child)))
                (split-string (or (ignore-errors
                                    (with-temp-buffer
                                      (insert-file-contents (format "/proc/%d/task/%d/children" pid pid))
                                      (buffer-string)))
                                  ""))))))

(defvar anthe-sysmon--paused nil
  "Whether btop is paused here.")

(defvar anthe-sysmon--last-cpu nil
  "The CPU time of btop and the time it was last seen to change.")

(defun anthe-sysmon--resume ()
  "Resume btop if it is paused."
  (when anthe-sysmon--paused
    (setq anthe-sysmon--paused nil
          ;; The watchdog counts again: a paused btop uses no CPU
          anthe-sysmon--last-cpu nil)
    (when-let* ((pid (anthe-sysmon--btop-pid)))
      (signal-process pid 'SIGCONT))))

(defun anthe-sysmon--sync-pause ()
  "Pause btop while its buffer is not displayed, and resume it when it is."
  (when-let* ((buffer (anthe-sysmon--buffer)))
    (let ((visible (get-buffer-window buffer t)))
      (cond ((and visible anthe-sysmon--paused)
             (anthe-sysmon--resume))
            ((not (or visible anthe-sysmon--paused))
             (when-let* ((pid (anthe-sysmon--btop-pid)))
               (setq anthe-sysmon--paused t)
               ;; Not SIGTSTP: btop handles it by restarting its collecting
               ;; thread, which sometimes deadlocks on resume, leaving the
               ;; clock running and the graphs frozen.  SIGSTOP freezes it as is.
               (signal-process pid 'SIGSTOP)))))))

(add-hook 'window-state-change-hook #'anthe-sysmon--sync-pause)

;; A watchdog for a btop that stops updating while displayed: it resumes a
;; btop stopped without being paused here, and restarts one that no longer
;; collects anything (its collecting thread using no CPU for a while)
(defvar anthe-sysmon--watchdog-timer nil)

(defun anthe-sysmon--stat (file)
  "Return the fields of FILE, a /proc stat file, after the name, or nil."
  (with-temp-buffer
    (when (ignore-errors (insert-file-contents file) t)
      ;; The name, in parentheses, may hold spaces: the fields come after it
      (and (re-search-forward ") " nil t)
           (split-string (buffer-substring (point) (point-max)))))))

(defun anthe-sysmon--collector-time (pid)
  "Return the CPU time of the threads of PID but the main one, in ticks.
The main thread of btop only draws the clock: the others collect the data."
  (let ((dir (format "/proc/%d/task/" pid)))
    (apply #'+ (mapcar (lambda (tid)
                         (let ((fields (anthe-sysmon--stat (concat dir tid "/stat"))))
                           ;; utime and stime, fields 14 and 15 counting the id and name
                           (+ (string-to-number (or (nth 11 fields) "0"))
                              (string-to-number (or (nth 12 fields) "0")))))
                       (remove (number-to-string pid)
                               (ignore-errors (directory-files dir nil "\\`[0-9]+\\'")))))))

(defun anthe-sysmon-restart ()
  "Start btop again, in the window displaying sysmon."
  (interactive)
  (let ((window (and (anthe-sysmon--buffer) (get-buffer-window (anthe-sysmon--buffer) t))))
    (anthe-sysmon-quit)
    (if (window-live-p window)
        (with-selected-window window (anthe-sysmon--start))
      (anthe-sysmon--start))))

(defun anthe-sysmon--watchdog ()
  "Resume btop if it stopped while displayed, and restart it if it is stuck."
  (when-let* ((buffer (anthe-sysmon--buffer))
              ((get-buffer-window buffer t))
              ((not anthe-sysmon--paused))
              (pid (anthe-sysmon--btop-pid)))
    (if (equal (car (anthe-sysmon--stat (format "/proc/%d/stat" pid))) "T")
        (progn
          (message "Sysmon: btop was stopped while displayed, resuming it")
          (setq anthe-sysmon--last-cpu nil)
          (signal-process pid 'SIGCONT))
      (let ((cpu (anthe-sysmon--collector-time pid)))
        (cond ((not (eql cpu (car anthe-sysmon--last-cpu)))
               (setq anthe-sysmon--last-cpu (cons cpu (float-time))))
              ((> (- (float-time) (cdr anthe-sysmon--last-cpu)) 20)
               (message "Sysmon: btop stopped collecting, restarting it")
               (anthe-sysmon-restart)))))))

(unless (timerp anthe-sysmon--watchdog-timer)
  (setq anthe-sysmon--watchdog-timer (run-with-timer 10 10 #'anthe-sysmon--watchdog)))

;;; Commands

(defun anthe-sysmon-show ()
  "Display sysmon in the selected window, or select the window displaying it."
  (interactive)
  (if-let* ((buffer (anthe-sysmon--buffer)))
      (if-let* ((window (get-buffer-window buffer)))
          (select-window window)
        (switch-to-buffer buffer))
    (unless (process-live-p anthe-sysmon--process)
      (anthe-sysmon--start))))

(defun anthe-sysmon-hide ()
  "Bury sysmon, showing the previous buffer of the selected window."
  (interactive)
  (with-current-buffer (window-buffer)
    (bury-buffer)))

(defun anthe-sysmon-quit ()
  "Close sysmon, btop with it."
  (interactive)
  (anthe-sysmon--resume)
  (when-let* ((buffer (anthe-sysmon--buffer)))
    (kill-buffer buffer))
  (when (process-live-p anthe-sysmon--process)
    (kill-process anthe-sysmon--process))
  (setq anthe-sysmon--process nil anthe-sysmon--paused nil))

;;;###autoload
(defun anthe-sysmon-toggle ()
  "Show sysmon, or hide it if the selected window displays it."
  (interactive)
  (if (equal (buffer-name (window-buffer)) anthe-sysmon-buffer-name)
      (anthe-sysmon-hide)
    (anthe-sysmon-show)))

(map! :leader
      :desc "System monitor" "k o m" #'anthe-sysmon-toggle)

(provide 'anthe-sysmon)
;;; anthe-sysmon.el ends here
