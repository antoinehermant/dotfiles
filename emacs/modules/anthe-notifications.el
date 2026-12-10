;;; anthe-notifications.el --- The notifications, reviewed in a buffer -*- lexical-binding: t; -*-
;;
;;; Commentary:
;;
;;  `SPC z l': dunst's notifications in a popup buffer, the latest first.
;;  Those on screen are dismissed into the list as it opens.  RET does the
;;  notification's action (the mail, the download, the week), d deletes,
;;  D deletes them all, s snoozes: it pops up again later, its action kept.
;;
;;  Dunst forgets who sent a notification once it is closed: a closed one's
;;  action never comes back to Emacs.  So the actions of Emacs's own are
;;  kept here, by id; the others pop up again, where `SPC z o' acts.
;;
;;; Code:

(require 'notifications)
(require 'tabulated-list)
(require 'anthe-control)

(defvar anthe-notifications--sent (make-hash-table)
  "Emacs's notifications by id: the arguments of `notifications-notify'.")

(defun anthe-notifications--record (notify &rest params)
  "Call NOTIFY with PARAMS, kept by the id it returns."
  (let ((id (apply notify params)))
    (when (integerp id) (puthash id params anthe-notifications--sent))
    id))

(advice-add 'notifications-notify :around #'anthe-notifications--record)

(defvar anthe-notifications--snoozed nil
  "The snoozed notifications: plists (:time :params :timer).")

(defun anthe-notifications--plain (text)
  "TEXT without its markup, on one line."
  (string-trim
   (replace-regexp-in-string
    "&amp;" "&"
    (replace-regexp-in-string
     "&lt;" "<"
     (replace-regexp-in-string
      "&gt;" ">"
      (replace-regexp-in-string
       "[ \t\n]+" " " (replace-regexp-in-string "<[^>]*>" "" (or text ""))))))))

(defun anthe-notifications--time (n)
  "When the notification N came, from dunst's time since boot."
  (let ((uptime (with-temp-buffer
                  (insert-file-contents "/proc/uptime")
                  (string-to-number (buffer-string)))))
    (time-subtract nil (- uptime (/ (cdr (assoc "timestamp" n)) 1e6)))))

(defun anthe-notifications--format-time (time)
  (format-time-string (if (= (time-to-days time) (time-to-days nil)) "%H:%M" "%a %-d %b %H:%M")
                      time))

(defun anthe-notifications--params (n)
  "The arguments to notify N again: Emacs's own, else its text."
  (or (gethash (cdr (assoc "id" n)) anthe-notifications--sent)
      (list :app-name (cdr (assoc "appname" n))
            :title (cdr (assoc "summary" n))
            :body (cdr (assoc "body" n))
            :urgency (intern (downcase (cdr (assoc "urgency" n)))))))

(defun anthe-notifications--entries ()
  (append
   (mapcar (lambda (s)
             (let ((params (plist-get s :params)))
               (list (cons 'snoozed s)
                     (vector (propertize (concat "⏰ " (anthe-notifications--format-time (plist-get s :time)))
                                         'face 'shadow)
                             (or (plist-get params :app-name) "")
                             (anthe-notifications--plain (plist-get params :title))
                             (anthe-notifications--plain (plist-get params :body))))))
           anthe-notifications--snoozed)
   (mapcar (lambda (n)
             ;; In bold, those whose action Emacs keeps
             (let ((actionable (plist-get (gethash (cdr (assoc "id" n)) anthe-notifications--sent)
                                          :on-action)))
               (list n
                     (vector (anthe-notifications--format-time (anthe-notifications--time n))
                             (cdr (assoc "appname" n))
                             (propertize (anthe-notifications--plain (cdr (assoc "summary" n)))
                                         'face (if actionable 'bold 'default))
                             (anthe-notifications--plain (cdr (assoc "body" n)))))))
           (anthe/dunst-history))))

(defun anthe-notifications--prune ()
  "Forget the actions of the notifications no longer anywhere."
  (let ((ids (mapcar (lambda (n) (cdr (assoc "id" n))) (anthe/dunst-history))))
    (maphash (lambda (id params)
               (unless (or (memq id ids)
                           (seq-some (lambda (s) (eq (plist-get s :params) params))
                                     anthe-notifications--snoozed))
                 (remhash id anthe-notifications--sent)))
             anthe-notifications--sent)))

(define-derived-mode anthe-notifications-mode tabulated-list-mode "Notifications"
  "The notifications: RET acts, d deletes, D deletes all, s snoozes, g refreshes."
  (setq tabulated-list-format [("Time" 16 nil) ("From" 12 nil) ("Summary" 40 nil) ("Body" 0 nil)]
        tabulated-list-padding 1)
  (add-hook 'tabulated-list-revert-hook #'anthe-notifications--refresh nil t)
  (tabulated-list-init-header))

(defun anthe-notifications--refresh ()
  (setq tabulated-list-entries (anthe-notifications--entries)))

(defun anthe-notifications-redisplay ()
  "List the notifications again, the point kept on the same line."
  (when-let* ((buffer (get-buffer "*notifications*")))
    (with-current-buffer buffer
      (let ((line (line-number-at-pos)))
        (anthe-notifications--refresh)
        (tabulated-list-print)
        (goto-char (point-min))
        (forward-line (1- (min line (max 1 (1- (line-number-at-pos (point-max)))))))))))

(defun anthe-notifications ()
  "Review the notifications, those on screen dismissed into the list."
  (interactive)
  (anthe/dunst-call "NotificationCloseAll")
  (anthe-notifications--prune)
  (let ((buffer (get-buffer-create "*notifications*")))
    (with-current-buffer buffer
      (unless (derived-mode-p 'anthe-notifications-mode) (anthe-notifications-mode))
      (anthe-notifications--refresh)
      (tabulated-list-print)
      (goto-char (point-min)))
    (pop-to-buffer buffer)))

(defun anthe-notifications--at-point ()
  (or (tabulated-list-get-id) (user-error "No notification here")))

(defun anthe-notifications--forget (entry)
  "Remove ENTRY, a notification or a snoozed one."
  (if (eq (car-safe entry) 'snoozed)
      (progn (cancel-timer (plist-get (cdr entry) :timer))
             (setq anthe-notifications--snoozed (delq (cdr entry) anthe-notifications--snoozed)))
    (anthe/dunst-call "NotificationRemoveFromHistory" :uint32 (cdr (assoc "id" entry)))))

(defun anthe-notifications-act ()
  "Do the notification's action (open the mail, the download...), and
remove it.  One not from Emacs pops up again, where `SPC z o' acts."
  (interactive)
  (let* ((entry (anthe-notifications--at-point))
         (params (if (eq (car-safe entry) 'snoozed)
                     (plist-get (cdr entry) :params)
                   (gethash (cdr (assoc "id" entry)) anthe-notifications--sent)))
         (action (plist-get params :on-action)))
    (cond
     (action
      (anthe-notifications--forget entry)
      (quit-window)
      (funcall action (or (cdr (assoc "id" entry)) 0) "default"))
     ((not (or params (eq (car-safe entry) 'snoozed)))
      (quit-window)
      (anthe/dunst-call "NotificationPopHistory" :uint32 (cdr (assoc "id" entry)))
      (message "Popped up again: SPC z o does its action"))
     (t (message "Nothing to open for this one")))))

(defun anthe-notifications-delete ()
  "Delete the notification at point."
  (interactive)
  (anthe-notifications--forget (anthe-notifications--at-point))
  (anthe-notifications-redisplay))

(defun anthe-notifications-delete-all ()
  "Delete all the notifications, the snoozed ones kept."
  (interactive)
  (when (y-or-n-p "Delete all the notifications? ")
    (anthe/dunst-call "NotificationClearHistory")
    (anthe-notifications-redisplay)))

(defvar anthe-notifications-snooze-choices
  '("10 min" "30 min" "1 hour" "3 hours" "tomorrow 8:00")
  "The snoozes offered; any duration `run-at-time' reads can be typed.")

(defun anthe-notifications--snooze-time (choice)
  "The time CHOICE says: a duration (\"45 min\"), or \"tomorrow H:MM\"."
  (if (string-match "\\`tomorrow \\([0-9]+\\):\\([0-9]+\\)\\'" choice)
      (let ((d (decode-time)))
        (encode-time (list 0 (string-to-number (match-string 2 choice))
                           (string-to-number (match-string 1 choice))
                           (1+ (decoded-time-day d)) (decoded-time-month d) (decoded-time-year d)
                           nil -1 (decoded-time-zone d))))
    (let ((seconds (timer-duration choice)))
      (unless seconds (user-error "Not a duration: %s" choice))
      (time-add nil seconds))))

(defun anthe-notifications-snooze (choice)
  "Snooze the notification at point: it pops up again after CHOICE."
  (interactive (list (completing-read "Snooze for: " anthe-notifications-snooze-choices)))
  (let* ((entry (anthe-notifications--at-point))
         (params (if (eq (car-safe entry) 'snoozed)
                     (plist-get (cdr entry) :params)
                   (anthe-notifications--params entry)))
         (time (anthe-notifications--snooze-time choice))
         (snoozed (list :time time :params params)))
    (anthe-notifications--forget entry)
    (plist-put snoozed :timer
               (run-at-time time nil
                            (lambda ()
                              (setq anthe-notifications--snoozed (delq snoozed anthe-notifications--snoozed))
                              (apply #'notifications-notify params)
                              (anthe-notifications-redisplay))))
    (push snoozed anthe-notifications--snoozed)
    (anthe-notifications-redisplay)
    (message "Snoozed until %s" (anthe-notifications--format-time time))))

(map! :map anthe-notifications-mode-map
      :n "RET" #'anthe-notifications-act
      :n "o" #'anthe-notifications-act
      :n "d" #'anthe-notifications-delete
      :n "x" #'anthe-notifications-delete
      :n "D" #'anthe-notifications-delete-all
      :n "s" #'anthe-notifications-snooze
      :n "g" #'anthe-notifications-redisplay
      :n "q" #'quit-window)

(map! :leader
      (:prefix "z"
       :desc "List, to act, delete, snooze" "l" #'anthe-notifications))

(provide 'anthe-notifications)
;;; anthe-notifications.el ends here
