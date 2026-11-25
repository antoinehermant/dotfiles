;;
;; Copyright (C) 2025 anthe
;;
;; Author: anthe <anthe@inspiron>
;; Maintainer: anthe <anthe@inspiron>
;; Created: February 26, 2025
;; Modified: February 26, 2025
;; Version: 0.0.1
;; Keywords: abbrev bib c calendar comm convenience data docs emulations extensions faces files frames games hardware help hypermedia i18n internal languages lisp local maint mail matching mouse multimedia news outlines processes terminals tex tools unix vc wp
;; Homepage: https://github.com/anthe/specifics-ubuntu
;; Package-Requires: ((emacs "24.3"))
;;
;; This file is not part of GNU Emacs.
;;
;;; Commentary:
;;
;;  Description
;;
;;; Code:




;; (use-package! exec-path-from-shell
;;   :config
;;   (exec-path-from-shell-initialize)
;;   (exec-path-from-shell-copy-env '("PATH")))

;; (let ((bashrc-path (expand-file-name "~/.bashrc")))
;;   (unless (file-exists-p bashrc-path)
;;     (error "No .bashrc file found at %s" bashrc-path))
;;   (shell-command (concat "source " bashrc-path " && env")))

;; ---------------------- EXWM -----------------------------------
;;
;;

;; (add-to-list 'load-path "~/.config/emacs/.local/elpa/xelb-0.21/")
;; (require 'exwm)
;; (require 'exwm-config)


(defun efs/exwm-init-hook ()
  (exwm-workspace-switch-create 1))

(defun efs/set-wallpaper ()
  (interactive)
  (start-process-shell-command
   ;; "feh" nil  "feh --bg-scale /usr/share/backgrounds/Einsamer_Raum_by_Orbite_Lambda.jpg")
   ;; "feh" nil "feh --bg-scale /usr/share/backgrounds/wallhaven-x8z9yo.jpg"))
   ;; "feh" nil "feh --bg-scale /usr/share/backgrounds/Resolute_Raccoon_Wallpaper_Dimmed_3840x2160.png"))
   ;; Then the lock screen's blurred wallpaper made again (bin/anthe-lock)
   "feh" nil "feh --bg-scale /usr/share/backgrounds/osselo-Ask_a_friend.jpg && anthe-lock --background"))
;; "feh" nil "feh --bg-scale /usr/share/backgrounds/98315-deep-space-wallpaper-1920x1080.jpg"))


;; (defun toggle-frame-transparency ()
;;  "Toggle transparency of Emacs frame."
;;   (interactive)
;;   (let ((alpha (frame-parameter nil 'alpha)))
;;     (set-frame-parameter
;;      nil 'alpha
;;      (if (eql (cond ((numberp alpha) alpha)
;;                     ((numberp (cdr alpha)) (cdr alpha))
;;                     ;; Also handle undocumented (<active> <inactive>) form.
;;                     ((numberp (cadr alpha)) (cadr alpha)))
;;               100)
;;               '(90 . 90) '(100 . 100)))))


(defun efs/exwm-update-class ()
  (exwm-workspace-rename-buffer exwm-class-name))
;; (defun efs/configure-window-by-class ()
;;   (interactive)
;;   (when (string-match-p "^Ncview" exwm-class-name)
;;     (exwm-floating-toggle-floating)
;;     (exwm-layout-toggle-mode-line)))
;; (defun efs/configure-window-by-class ()
;;   (interactive)
;;   (pcase exwm-class-name
;;   ("Ncview" (exwm-floating-toggle-floating))))
;; (defun efs/configure-window-by-class ()
;;   "Configure window properties based on the class name."
;;   (interactive)
;;   (when (string-match-p "\\`Ncview\\(?:<2>\\)?\\'" exwm-class-name)
;;     (exwm-floating-toggle-floating))
;;   (when (string-match-p "\\`Matplotlib\\(?:<2>\\)?\\'" exwm-class-name)
;;     (exwm-floating-toggle-floating)))
;;
;;
;; (defun efs/configure-window-by-class ()
;;   (interactive)
;;   (pcase exwm-class-name
;;     ("Ncview" (exwm-floating-toggle-floating)
;;            (exwm-layout-toggle-mode-line))))

(defvar anthe/exwm-floating-classes '("Ncview" "Matplotlib" "VirtualBox Manager")
  "The X window classes always floating, all their windows, any case.")

(defun anthe/exwm-floating-p ()
  "Whether the X window being managed is to float: its class, or its
instance's, is in `anthe/exwm-floating-classes'."
  (let ((case-fold-search t))
    (seq-some (lambda (class)
                (or (string-equal-ignore-case class (or exwm-class-name ""))
                    (string-equal-ignore-case class (or exwm-instance-name ""))))
              anthe/exwm-floating-classes)))

(defun efs/run-in-background (command)
  (let ((command-parts (split-string command "[ ]+")))
    (apply #'call-process `(,(car command-parts) nil 0 nil ,@(cdr command-parts)))))

(defun anthe/philips-display ()
  (interactive)
  (when (string-match-p "philips" (shell-command-to-string "autorandr --detected"))
    (shell-command "xrandr --newmode \"2560x1440_60.00\" 312.25 2560 2752 3024 3488 1440 1443 1448 1493 -hsync +vsync")
    (shell-command "xrandr --addmode DP-1 \"2560x1440_60.00\"")
    (shell-command "xrandr --output DP-1 --mode \"2560x1440_60.00\"")))

(defun efs/update-displays ()
  (interactive)
  ;; (efs/run-in-background "autorandr --change --force")
  (shell-command "autorandr --change --force")
  (anthe/philips-display)
  (exwm-randr-refresh)
  (efs/set-wallpaper))


;; Bind the toggle function to the Super key
(defun efs/exwm-update-title ()
  (when (string-match-p "firefox" exwm-class-name)
    (exwm-workspace-rename-buffer (format "%s" exwm-title)))
  (when (string-match-p "qutebrowser" exwm-class-name)
    (exwm-workspace-rename-buffer (format "%s" exwm-title)))
  (when (string-match-p "libreoffice-impress" exwm-class-name)
    (exwm-workspace-rename-buffer (format "%s" exwm-title)))
  (when (string-match-p "Ncview" exwm-class-name)
    (exwm-workspace-rename-buffer (format "%s" exwm-title))))

(defun my-toggle-mouse ()
  "Toggle mouse inhibition by calling several functions"
  (interactive)
  (if (and inhibit-mouse-mode disable-mouse-mode)
      ;; If both modes are active, deactivate them
      (progn
        (inhibit-mouse-mode -1)
        (disable-mouse-mode -1))
    ;; If either mode is inactive, activate them
    (progn
      (inhibit-mouse-mode 1)
      (disable-mouse-mode 1))))

(global-set-key (kbd "s-t m") 'my-toggle-mouse)

(require 'evil)
;; (require 'exwm)

;; (evil-define-state exwm
;;   "`exwm state' interfacing exwm mode."
;;   :tag " <X> "
;;   :enable (motion)
;;   :message "-- EXWM --"
;;   :intput-method f
;;   :entry-hook (evil-exwm-state/enter-exwm))

;; (evil-define-state exwm-insert
;;   "Replace insert state in `exwm state'."
;;   :tag " <X> "
;;   :enable (motion)
;;   :message "-- EXWM-INSERT --"
;;   :input-method t
;;   :entry-hook (evil-exwm-state/enter-exwm-insert))

;; (defun evil-exwm-state/escape-exwm ()
;;   "Quit `evil-exwm-insert-state'."
;;   (interactive)
;;   (evil-exwm-state))

;; (defun evil-exwm-state/enter-exwm-insert ()
;;   "Quit `evil-exwm-insert-state'."
;;   (call-interactively 'exwm-input-release-keyboard))

;; (defun evil-exwm-state/enter-exwm ()
;;   "Quit `evil-exwm-insert-state'."
;;   (call-interactively 'exwm-input-grab-keyboard))

;; (define-key evil-exwm-state-map "i" 'evil-exwm-insert-state)

;; ;; Ensure initial state is char mode / exwm-insert
;; (setq exwm-manage-configurations '((t char-mode t)))
;; (evil-set-initial-state 'exwm-mode 'exwm-insert)

;; (defun my/leave-exwm ()
;;   (exwm-input-grab-keyboard))

;; (defun my/set-exwm-to-line-mode ()
;;   "Set the previous EXWM buffer to line mode."
;;   (when (and (bound-and-true-p exwm--last-buffer)
;;              (buffer-live-p exwm--last-buffer)
;;              (with-current-buffer exwm--last-buffer exwm--buffer))
;;     (with-current-buffer exwm--last-buffer
;;       (exwm-input-grab-keyboard))))

;; ;; Use a timer to defer the action
;; (defun my/leave-exwm ()
;;   (run-at-time 2 nil 'exwm-input-grab-keyboard))

;; (add-to-list 'load-path "~/.config/emacs/.local/elpa/exwm-0.35/")
;; (add-to-list 'load-path "~/.config/emacs/.local/elpa/xelb-0.23")
;; Locked after 20 minutes idle (X's screen saver, which xss-lock waits for),
;; the screen off a minute later; usually locked by hand before
(defvar anthe-lock-idle (* 20 60)
  "Seconds idle before the screen locks.")

(defun anthe-lock--set-idle ()
  "Lock after `anthe-lock-idle', and turn the screen off a minute later."
  (let ((idle (number-to-string anthe-lock-idle)))
    (call-process "xset" nil 0 nil "s" idle idle
                  "+dpms" "dpms" "0" "0" (number-to-string (+ anthe-lock-idle 60)))))

(use-package! exwm
  :config

  ;; (add-hook 'exwm-init-hook #'efs/exwm-init-hook)
  ;; Set the default number of workspaces
  (setq exwm-workspace-number 2)

  ;; This is needed to switch between char and line mode (with evil in line mode)
  ;; (setq exwm-input-line-mode-passthrough t)

  ;; When window "class" updates, use it to set the buffer name
  (add-hook 'exwm-update-class-hook #'efs/exwm-update-class)

  ;; (add-hook 'exwm-workspace-switch-hook 'my/leave-exwm)

  (add-hook 'exwm-update-title-hook #'efs/exwm-update-title)
  ;; (add-hook 'exwm-manage-finish-hook #'efs/set-ncview-floating)
  ;; Some windows always float, decided as EXWM takes each, before it shows:
  ;; toggling it after (`exwm-floating-toggle-floating' in
  ;; `exwm-manage-finish-hook') toggled the selected window's, not always the new
  ;; one (a second matplotlib figure, ncview's other windows)
  (setq exwm-manage-configurations '(((anthe/exwm-floating-p) floating t)))

  (add-hook 'exwm-mode-hook #'doom-mark-buffer-as-real-h)

  ;; A new window's buffer joins the workspace it opens in: Doom adds a buffer
  ;; only when switched to, which EXWM showing it isn't
  (defun anthe/exwm-add-to-workspace ()
    "Add this new EXWM buffer to the current workspace."
    (when (bound-and-true-p persp-mode)
      (persp-add-buffer (current-buffer) (get-current-persp) nil)))
  (add-hook 'exwm-manage-finish-hook #'anthe/exwm-add-to-workspace)

  (setq exwm-layout-show-all-buffers t)
  (setq exwm-workspace-show-all-buffers t)
  (setq exwm-workspace-warp-cursor t)
  ;; (setq mouse-autoselect-window t
  ;;       focus-follows-mouse t)

  ;; (setq exwm-workspace-minibuffer-position 'bottom)
  ;; (add-hook 'exwm-randr-screen-change-hook #'my-exwm-workspace-transparency)
  ;; (add-hook 'exwm-manage-finish-hook #'my-exwm-workspace-transparency)


  ;; These keys should always pass through to Emacs
  (setq exwm-input-prefix-keys
        '(?\C-x
          ;; ?\C-c
          ;; ?\C-u
          ?\C-h
          ?\M-x
          ?\M-i
          ?\M-k
          ?\M-`
          ?\M-&
          ?\M-:
          ?\C-\M-j  ;; Buffer list
          ?\C-`
          ?\C-\ ;; Ctrl+Space
          ?\\
          ?\M-m))

  ;; (push ?\i exwm-input-prefix-keys)
  ;; (push (kbd "C-ESC") exwm-input-prefix-keys)
  ;; (push (kbd "M-m") exwm-input-prefix-keys)
  ;; Ctrl+Q will enable the next key to be sent directly
  (define-key exwm-mode-map [?\C-q] 'exwm-input-send-next-key)
  ;; (global-set-key (kbd "s-/") 'counsel-linux-app)
  ;; (global-set-key (kbd "s-,") 'switch-to-buffer)
  ;; (setq exwm-manage-configurations
  ;;       '(((equal exwm-class-name "ncview")
  ;;          floating t)))
  ;; Set up global key bindings.  These always work, no matter the input state!
  ;; Keep in mind that changing this list after EXWM initializes has no effect.
  (setq exwm-input-global-keys
        `(
          ;; Move between windows
          ;; ([?\s-h] . windmove-left)
          ;; ([?\s-l] . windmove-right)
          ;; ([?\s-k] . windmove-up)
          ;; ([?\s-j] . windmove-down)

          ([?\s-v] . evil-window-vsplit)
          ([?\s-s] . evil-window-split)
          ([?\s-c] . evil-window-delete)

          ([?\s-,] . switch-to-buffer)
          ([?\s-.] . find-file)
          ([?\s-`] . (lambda () (interactive) (exwm-workspace-switch-create 0)))
          ([?\s-/] . app-launcher-run-app)
          ([?\s-m] . exwm-toggle-local-mode)
          ;; Launch applications via shell command
          ([?\s-&] . (lambda (command)
                       (interactive (list (read-shell-command "$ ")))
                       (start-process-shell-command command nil command)))

          ;; Switch workspace
          ([?\s-w] . exwm-workspace-switch)
          ;; 's-N': Switch to certain workspace with Super (Win) plus a number key (0 - 9)
          ,@(mapcar (lambda (i)
                      `(,(kbd (format "s-%d" i)) .
                        (lambda ()
                          (interactive)
                          (exwm-workspace-switch-create ,i))))
                    (number-sequence 0 1))
          ))

  ;; (add-to-list 'load-path "/home/anthe/.config/emacs/.local/elpa/exwm-0.33")
  (require 'exwm-randr)
  (exwm-randr-mode)
  ;; disable this after having saved your config with autorandr --save <name-of-confg>
  ;; (shell-command "xrandr" nil "xrandr --output eDP-1 --primary --mode 1920x1200 --pos 0x0 --rotate normal --output HDMI-1 --off --output DP-1 --mode 2560x1440 --pos 0x0 --rotate normal --output DP-2 --off")
  ;; (when (display-graphic-p)
  ;;         (start-process-shell-command "xrandr-setup" nil "~/.screenlayout/mysetup.sh"))

  ;; The workspaces follow the monitors plugged in, and unknown monitors
  ;; extend the laptop screen (SPC k m m mirrors it), see anthe-monitors
  (require 'anthe-monitors)
  ;; And each monitor has its own list of Doom workspaces
  (require 'anthe-workspaces)

  ;; (setq exwm-randr-workspace-monitor-plist '(0 "eDP-1"
  ;;                                            1 "DP-1-2-2"
  ;;                                            2 "DP-1-3-3"))
  ;; (setq exwm-randr-workspace-monitor-plist '(0 "eDP-1"
  ;;                                            1 "HDMI-1"))
  ;; (setq exwm-randr-workspace-monitor-plist '(1 "DP-1" 2 "DP-1" 3 "DP-1" 4 "DP-1" 5 "DP-1"))
  ;; (setq exwm-randr-workspace-monitor-plist '(1 "HDMI-1" 2 "HDMI-1" 3 "HDMI-1" 4 "HDMI-1" 5 "HDMI-1"))

  ;; (setq exwm-randr-workspace-monitor-plist '(2 "HDMI-1" 3 "DP-1"))

  ;; (setq exwm-randr-workspace-monitor-plist '(1 "eDP-1" 1 "DP-1"
  ;;                                            2 "eDP-1" 2 "DP-1"
  ;;                                            3 "eDP-1" 3 "DP-1"
  ;;                                            4 "eDP-1" 4 "DP-1"
  ;;                                            5 "eDP-1" 5 "DP-1"
  ;;                                            6 "eDP-1" 6 "DP-1"
  ;;                                            0 "eDP-1" 10 "eDP-1"))

  ;; (setq exwm-randr-workspace-monitor-plist '(1 "eDP-1" 1 "HDMI-1"
  ;;                                            2 "eDP-1" 2 "HDMI-1"
  ;;                                            3 "eDP-1" 3 "HDMI-1"
  ;;                                            4 "eDP-1" 4 "HDMI-1"
  ;;                                            5 "eDP-1" 5 "HDMI-1"
  ;;                                            6 "eDP-1" 6 "HDMI-1"
  ;;                                            0 "eDP-1" 10 "eDP-1"))


  (efs/set-wallpaper)
  (set-frame-parameter nil 'alpha-background 85)
  (add-to-list 'default-frame-alist '(alpha-background . 85))
  ;; Function to configure touchpad settings
  ;; (defun configure-touchpad ()
  ;; "Configure touchpad settings using xinput."
  ;; (let ((touchpad-id
  ;;         (shell-command-to-string "xinput | rg Touchpad | awk -F'id=' '{print $2}' | awk '{print $1}'")))
  ;; (shell-command (format "xinput set-prop %s \"libinput Tapping Enabled\" 1" touchpad-id))
  ;; (shell-command (format "xinput set-prop %s \"libinput Natural Scrolling Enabled\" 1" touchpad-id))))

  ;; ;; Call the function to configure touchpad
  ;; (configure-touchpad)

  ;; (defun brightness-up ()
  ;;   "Increase brightness by 10%"
  ;; (interactive)
  ;; (shell-command "brightnessctl set +5%"))

  ;; (defun brightness-down ()
  ;;   "Decrease brightness by 10%"
  ;; (interactive)
  ;; (shell-command "brightnessctl set 5%-"))

  ;; (global-set-key (kbd "<XF86MonBrightnessUp>") 'brightness-up)
  ;; (global-set-key (kbd "<XF86MonBrightnessDown>") 'brightness-down)

  (defun redshift-down ()
    "Increase brightness by 10%"
    (interactive)
    (start-process-shell-command "redshift" nil "redshift -O 6000"))

  (defun redshift-up ()
    "Decrease brightness by 10%"
    (interactive)
    (start-process-shell-command "redshift" nil "redshift -x"))

  (exwm-input-set-key  (kbd "M-<XF86MonBrightnessUp>") 'redshift-up)
  (exwm-input-set-key  (kbd "M-<XF86MonBrightnessDown>") 'redshift-down)

  (defun flameshot-gui ()
    "Take a screen shot with flameshot (gui version)"
    (interactive)
    (start-process-shell-command "flameshot" nil "flameshot gui"))

  (exwm-input-set-key (kbd "<print>") 'flameshot-gui)

  (setq desktop-environment-screenshot-directory "~/documents/pictures/Screenshots")

  (exwm-input-set-key (kbd "s-m") 'exwm-toggle-local-mode)
  (exwm-input-set-key (kbd "s-o c") 'citar-open)
  (exwm-input-set-key (kbd "s-o v") 'multi-vterm)
  (exwm-input-set-key (kbd "s-o g") 'gptel)
  ;; (exwm-input-set-key (kbd "s-.") 'find-file)
  (exwm-input-set-key (kbd "s-b k") 'kill-current-buffer)
  (exwm-input-set-key (kbd "s-b R") 'rename-buffer)
  (exwm-input-set-key (kbd "s-f r") 'consult-recent-file)
  (exwm-input-set-key (kbd "s-<right>") (lambda () (interactive) (exwm-floating-move 20 0)))
  (exwm-input-set-key (kbd "s-<left>") (lambda () (interactive) (exwm-floating-move -20 0)))
  (exwm-input-set-key (kbd "s-<down>") (lambda () (interactive) (exwm-floating-move 0 20)))
  (exwm-input-set-key (kbd "s-<up>") (lambda () (interactive) (exwm-floating-move 0 -20)))
  (exwm-input-set-key  (kbd "s-h") 'anthe/windmove-left-or-hide-floating)
  (exwm-input-set-key (kbd "s-t f") 'exwm-floating-toggle-floating)
  ;; exwm-evil handles insert and normal states, this is a way back should a window get stuck in char mode
  (exwm-input-set-key (kbd "s-<escape>") 'exwm-reset)

  (exwm-input-set-key (kbd "s-`") '(lambda () (interactive) (exwm-workspace-switch-create 0)))
  ;; (exwm-input-set-key (kbd "s-0") '(lambda () (interactive) (exwm-workspace-switch-create 10)))

  ;; (defun my/exwm-ensure-normal-state ()
  ;; (when (derived-mode-p 'exwm-mode)
  ;; (evil-normal-state)))
  ;; (add-hook 'buffer-list-update-hook #'my/exwm-ensure-normal-state)

  ;; (add-hook 'exwm-manage-finish-hook (lambda () (call-interactively #'exwm-input-grab-keyboard)))
  ;; (add-hook 'exwm-workspace-switch-hook (lambda () (call-interactively #'exwm-input-grab-keyboard)))
  ;; ;; (add-hook 'exwm-workspace-switch-hook 'exwm-input-grab-keyboard)
  ;; (advice-add #'exwm-input-grab-keyboard :after (lambda (&optional id) (evil-normal-state)))
  ;; (advice-add #'exwm-input-release-keyboard :after (lambda (&optional id) (evil-insert-state)))
  ;; (general-define-key
  ;; :keymaps 'exwm-mode-map
  ;; :states 'normal
  ;; "i" #'exwm-input-release-keyboard)

  ;; (exwm-input-set-key (kbd "<f9>") #'exwm-input-toggle-keyboard)

  (efs/run-in-background "dunst")
  ;; Mounts USB drives and SD cards as they are plugged in, on
  ;; /run/media/anthe/LABEL, and says so; SPC k u ejects one (anthe-bar.el)
  (efs/run-in-background "udiskie --automount --notify --no-tray --no-file-manager")
  ;; Locks the screen before the laptop sleeps (lid closed) and after the
  ;; screen saver's `anthe-lock-idle' (bin/anthe-lock); not with caffeine on
  (anthe-lock--set-idle)
  (efs/run-in-background "xss-lock -- anthe-lock")

  (exwm-wm-mode))

;; (add-to-list 'load-path "/home/anthe/.config/emacs/.local/other/qutebrowser.el/")
;; (require 'qutebrowser)

;; (add-to-list 'load-path "/home/anthe/.config/emacs/.local/other/desktop-environment/")
(use-package! desktop-environment
  :after exwm
  :config (desktop-environment-mode)
  :custom
  (desktop-environment-brightness-small-increment "2%+")
  (desktop-environment-brightness-small-decrement "2%-")
  (desktop-environment-brightness-normal-increment "5%+")
  (desktop-environment-brightness-normal-decrement "5%-"))

;; (add-to-list 'load-path "/home/anthe/.config/emacs/.local/evil-exwm-state.el")

;; (use-package! exwm-evil :recipe
;;   (:host github :repo "LemonBreezes/exwm-evil"))
(add-to-list 'load-path "~/.config/emacs/.local/other/exwm-evil/")
(use-package exwm-evil
  :after exwm
  :config
  (add-hook 'exwm-manage-finish-hook #'enable-exwm-evil-mode)
  (cl-pushnew 'escape exwm-input-prefix-keys)

  ;; If you want to force enable exwm-evil-mode in any buffer, use:
  ;; (exwm-evil-enable-unconditionally)

  ;; We will disable `C-c' in insert state.
  ;; (define-key exwm-mode-map (kbd "C-c") nil)
  ;; (define-key exwm-mode-map (kbd "escape") nil)

  (map! :map exwm-mode-map
        :localleader
        (:prefix ("d" . "debug")
         :desc "Clear debug buffer" "l" #'xcb-debug:clear
         :desc "Insert mark into the debug buffer" "m" #'xcb-debug:mark
         :desc "Enable debug logging" "t" #'exwm-debug)
        :desc "Toggle fullscreen" "f" #'exwm-layout-toggle-fullscreen
        :desc "Hide floating window" "h" #'exwm-floating-hide
        :desc "Send next key" "q" #'exwm-input-send-next-key
        :desc "Toggle floating" "SPC" #'exwm-floating-toggle-floating
        :desc "Send escape" "e e" (cmd! (exwm-evil-send-key 1 'escape))
        :desc "Toggle modeline" "m" #'exwm-layout-toggle-mode-line))

;; Lock the screen: black until the password and Enter.  Everything goes on
;; running behind it; the away lock also keeps the laptop from sleeping until
;; unlocked, lid closed or not, so Claude can work while you're away
(defun anthe-lock ()
  "Lock the screen.  Closing the lid still suspends the laptop."
  (interactive)
  (start-process "anthe-lock" nil "anthe-lock"))

(defun anthe-lock-away ()
  "Lock the screen and keep the laptop awake until unlocked, lid closed or not."
  (interactive)
  (start-process "anthe-lock" nil "anthe-lock" "--away"))

(map! :leader
      :desc "Lock the screen" "k z" #'anthe-lock
      :desc "Lock, keep working" "k Z" #'anthe-lock-away)

;; Caffeine: the screen neither locks nor goes off however long idle (a talk,
;; a film, a long read); closing the lid still locks and sleeps.  The cup
;; next to the battery in the bar shows it, and a click switches it
(define-minor-mode anthe-caffeine-mode
  "Keep the screen on and unlocked however long idle."
  :global t
  (if anthe-caffeine-mode
      (call-process "xset" nil 0 nil "s" "off" "-dpms")
    (anthe-lock--set-idle))
  (when (fboundp 'anthe-bar--look) (anthe-bar--look))
  (message "Caffeine %s" (if anthe-caffeine-mode "on: the screen stays on"
                           (format "off: locked after %d minutes idle" (/ anthe-lock-idle 60)))))

(map! :leader :desc "Caffeine (screen stays on)" "k t z" #'anthe-caffeine-mode)

;; The compositor: picom (rounded applications gliding into place, the
;; wallpaper blurred behind Emacs, rcfiles/picom/picom.conf), or the old
;; compton, should picom misbehave (SPC k t o).  exwm/start-exwm.sh starts
;; the one named in ~/.cache/anthe-compositor, picom by default.
(defvar anthe-compositor-file (expand-file-name "~/.cache/anthe-compositor"))

(defun anthe-compositor-switch ()
  "Switch between picom and compton, from now on and at the next logins."
  (interactive)
  (let ((next (if (zerop (call-process "pgrep" nil nil nil "-x" "picom")) "compton" "picom")))
    (call-process "pkill" nil nil nil "-x" "picom")
    (call-process "pkill" nil nil nil "-x" "compton")
    (with-temp-file anthe-compositor-file (insert next "\n"))
    ;; Once the other one has let go of the screen
    (run-at-time 0.5 nil #'make-process :name next :command (list next) :noquery t)
    (message "Compositor: %s, at the next logins too" next)))

(map! :leader :desc "Compositor picom/compton" "k t o" #'anthe-compositor-switch)

;; remap capslock to ctrl
(shell-command "setxkbmap -layout us -variant altgr-intl")
(shell-command "xmodmap ~/.dotfiles/.xmodmap")
;; Execute shell commands to set keyboard repeat rate
(shell-command "xset r rate 220 30")

;; (global-set-key (kbd "s-l") 'windmove-right)
(global-set-key (kbd "s-x") 'evil-window-exchange)

(defvar is-window-floating nil
  "is the current buffer floating?")

(defun anthe/windmove-left-or-hide-floating ()
  (interactive)
  (if (eq exwm--floating-frame nil)
      (progn
        (setq is-window-floating nil))
    (progn
      (setq is-window-floating t)))
  (if is-window-floating
      (exwm-floating-hide)
    (windmove-left)))

(require 'anthe-qutebrowser)

;; A top bar: workspaces, date and time, Bluetooth, network, battery (SPC t B)
(require 'anthe-bar)

;; (add-to-list 'load-path "/home/anthe/.config/emacs/.local/other")

;; ---------- ivy and counsel -------------------
;; Customize the appearance of the ivy-current-match face
;; (custom-set-faces!
;;   '(ivy-current-match :background "#21242b"))

;; Bind s-SPC to counsel-linux-app globally

;; (require 'ivy)
;; (use-package ivy
;;   :diminish
;;   :bind (("C-s" . swiper)
;;          :map ivy-minibuffer-map
;;          ("TAB" . ivy-alt-done)
;;          ("C-l" . ivy-alt-done)
;;          ("C-j" . ivy-next-line)
;;          ("C-k" . ivy-previous-line)
;;          :map ivy-switch-buffer-map
;;          ("C-k" . ivy-previous-line)
;;          ("C-l" . ivy-done)
;;          ("C-d" . ivy-switch-buffer-kill)
;;          :map ivy-reverse-i-search-map
;;          ("C-k" . ivy-previous-line)
;;          ("C-d" . ivy-reverse-i-search-kill))
;;   :config
;;   (ivy-mode 1))

;; (use-package ivy-rich
;;   :init
;;   (ivy-rich-mode 1))

;; (setq vertico-multiform-mode nil)

(provide 'exwm-desktop)
;;; desktop.el ends here
