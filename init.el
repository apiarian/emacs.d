;;; init.el --- Personal Emacs configuration -*- lexical-binding: t; -*-

;; Adding a package:
;;   1. Add a (use-package foo :ensure t) declaration in the appropriate section
;;   2. Eval it with C-M-x to install immediately, or restart Emacs
;;
;; Reinstalling all packages (e.g. on a fresh machine):
;;   M-x package-refresh-contents, then restart Emacs
;;
;; Updating packages:
;;   Emacs (MELPA):  M-x package-upgrade-all

;; Load host-specific config if exists
;; To find your hostname, run in terminal: hostname
;; Or in Emacs: M-: (system-name)
;; Then create file: init-{hostname}.el (e.g., init-COMP-KKVCV56XMN.el)
;; Host configs set my-host-packages to control optional package loading (go, typescript, slime)
(let ((host-init (concat user-emacs-directory "init-" (system-name) ".el")))
  (when (file-exists-p host-init)
    (load host-init)))

(defvar my-host-packages nil
  "List of optional package features enabled on this host.
Set in host-specific init-{hostname}.el files.
Supported values: go, typescript, slime.")

(defvar my-gptel-setup-fn nil
  "Per-host gptel configuration thunk.
Set in `init-{hostname}.el' to a function that configures
`gptel-backend' and `gptel-model' for the host (different keys,
models, or even different backends across machines).  Called inside
`gptel''s `:config' block.")

;;;; Package Infrastructure

(set-language-environment "UTF-8")
(setenv "LC_CTYPE" "en_US.UTF-8")

(require 'package)
(add-to-list 'package-archives
	     '("melpa" . "https://melpa.org/packages/") t)
(add-to-list 'package-archives
             '("nongnu" . "https://elpa.nongnu.org/nongnu/") t)

(setq auth-sources '("~/.authinfo"))

;;;; General Settings

(if window-system
    (tool-bar-mode -1))
(global-auto-revert-mode 1)
(setq register-preview-delay 0)
(setq project-mode-line 1)

;; New tab default: project root or scratch
(defun my-new-tab-default ()
  (if-let* ((proj (project-current)))
      (dired (project-root proj))
    (switch-to-buffer (get-buffer-create "*scratch*"))))

;; Window zoom (tab-based, like tmux Z)
(defvar my-zoom-active nil "Non-nil when current tab is a zoom tab.")

(defun my-toggle-zoom ()
  "Toggle zoom: open current buffer in a new tab, or close zoom tab."
  (interactive)
  (if my-zoom-active
      (progn (setq my-zoom-active nil)
             (tab-close))
    (let ((buf (current-buffer)))
      (tab-new)
      (switch-to-buffer buf)
      (delete-other-windows)
      (setq my-zoom-active t))))

(unless (assq 'my-zoom-active (default-value 'mode-line-format))
  (setq-default mode-line-format
                (cons '(my-zoom-active (:propertize " Z " face (:inverse-video t)))
                      (default-value 'mode-line-format))))

(global-set-key (kbd "C-x t z") #'my-toggle-zoom)

;; Mode-line close button
(progn
  (defun my-mode-line-close-window (event)
    "Close the window whose mode-line was clicked."
    (interactive "e")
    (delete-window (posn-window (event-start event))))

  (let ((map (make-sparse-keymap)))
    (define-key map [mode-line mouse-1] #'my-mode-line-close-window)
    (setq my-mode-line-close-button
          `(" "
            (:propertize "×"
                         face (:weight bold)
                         mouse-face mode-line-highlight
                         help-echo "mouse-1: Close this window"
                         local-map ,map))))
  (put 'my-mode-line-close-button 'risky-local-variable t)

  ;; Org back button (buffer-local; set in org buffers by my-org-link-nav-mode)
  (defun my-org-mark-ring-back (event)
    "Go back in org mark ring via mode-line click."
    (interactive "e")
    (with-selected-window (posn-window (event-start event))
      (org-mark-ring-goto)))

  (let ((map (make-sparse-keymap)))
    (define-key map [mode-line mouse-1] #'my-org-mark-ring-back)
    (setq my-org-back-button-active
          `(" " (:propertize "←"
                             face (:weight bold)
                             mouse-face mode-line-highlight
                             help-echo "mouse-1: Back (org-mark-ring)"
                             local-map ,map))))

  (defvar-local my-org-back-button nil)
  (put 'my-org-back-button 'risky-local-variable t)

  ;; Right-aligned section — both buttons pinned to the right edge regardless of mode clutter
  (defvar my-mode-line-right-buttons
    `((:eval
       (let* ((r (format-mode-line
                  '(my-org-back-button my-mode-line-close-button)))
              (w (string-width r)))
         (propertize " " 'display
                     `((space :align-to (- right ,w))))))
      my-org-back-button
      my-mode-line-close-button))
  (put 'my-mode-line-right-buttons 'risky-local-variable t)

  (unless (memq 'my-mode-line-right-buttons (default-value 'mode-line-format))
    (setq-default mode-line-format
                  (append (default-value 'mode-line-format)
                          '(my-mode-line-right-buttons)))))

(use-package minions
  :ensure t
  :config
  (minions-mode 1))

;; New frames open *scratch* instead of cloning current buffer
(defun my-frame-scratch (frame)
  (with-selected-frame frame
    (switch-to-buffer "*scratch*")))
(add-hook 'after-make-frame-functions #'my-frame-scratch)

;; Window dividers
(setq window-divider-default-right-width 3)
(setq window-divider-default-bottom-width 3)
(window-divider-mode 1)

;; macOS compatibility
(when (and (eq system-type 'darwin) (executable-find "gls"))
  (setq insert-directory-program "gls"))
(when (and (eq system-type 'darwin)
           (not (string-match-p "/opt/homebrew/bin" (getenv "PATH"))))
  (setenv "PATH" (concat (getenv "PATH") ":/opt/homebrew/bin"))
  (add-to-list 'exec-path "/opt/homebrew/bin" t))
(let ((volta-bin (expand-file-name "~/.volta/bin")))
  (when (and (file-directory-p volta-bin)
             (not (string-match-p "\\.volta/bin" (getenv "PATH"))))
    (setenv "PATH" (concat (getenv "PATH") ":" volta-bin))
    (add-to-list 'exec-path volta-bin t)))

;; Files and backups
(setq dired-isearch-filenames 'dwim)
(setq isearch-wrap-pause 'no)
(setq backup-directory-alist '(("." . "~/.emacs.d/backups")))
(setq delete-old-versions t)
(setq kept-old-versions 10)
(setq kept-new-versions 10)
(setq backup-by-copying t)
(setq vc-make-backup-files t)
(setq version-control t)

;; Back up on every save, not just the first save per session.
;; Emacs only backs up a buffer once per session by default; a long-lived
;; daemon means backups effectively freeze. Reset the flag before each save.
(defun my/force-backup-of-buffer ()
  (setq buffer-backed-up nil))
(add-hook 'before-save-hook #'my/force-backup-of-buffer)

;; Keep auto-save files out of project directories
(make-directory "~/.emacs.d/auto-saves/" t)
(setq auto-save-file-name-transforms
      '((".*" "~/.emacs.d/auto-saves/" t)))

;; Don't create lock files (.#foo)
(setq create-lockfiles nil)

;; Prevent accidental quits
(global-unset-key (kbd "C-x C-c"))
(setq confirm-kill-emacs 'y-or-n-p)

;; Disable mail composition
(global-unset-key (kbd "C-x m"))
(global-unset-key (kbd "C-x 4 m"))

;; see also https://www.masteringemacs.org/article/mastering-key-bindings-emacs
(global-set-key (kbd "C-M-o") 'browse-url-at-point)

;;;; Theme

;; modus-themes is built into Emacs 28+
(use-package modus-themes :ensure nil :defer t)

(defvar my-current-theme-is-dark :unknown
  "Track current theme to avoid unnecessary reloads.")

(defvar my-theme-sync-timer nil
  "Timer for macOS theme auto-sync.")

(defvar my-theme-manual-override nil
  "When non-nil, auto-sync is disabled.")

(defun my-select-dark-theme ()
  "Load the dark theme."
  (load-theme 'modus-vivendi-tinted t))

(defun my-select-light-theme ()
  "Load the light theme."
  (load-theme 'modus-operandi-tinted t))

(defun my-toggle-theme ()
  "Toggle between light and dark themes, disabling auto-sync."
  (interactive)
  (setq my-theme-manual-override t)
  (setq my-current-theme-is-dark (not my-current-theme-is-dark))
  (mapc #'disable-theme custom-enabled-themes)
  (if my-current-theme-is-dark
      (my-select-dark-theme)
    (my-select-light-theme)))

;; macOS: auto-switch theme based on system appearance
(when (and (eq system-type 'darwin)
           (display-graphic-p))
  (defun my-macos-dark-mode-p ()
    "Return t if macOS is in dark mode."
    (string= "Dark"
             (string-trim
              (shell-command-to-string
               "defaults read -g AppleInterfaceStyle 2>/dev/null"))))

  (defun my-sync-theme-with-system ()
    "Sync Emacs theme with macOS appearance."
    (unless my-theme-manual-override
      (let ((is-dark (my-macos-dark-mode-p)))
        (unless (eq is-dark my-current-theme-is-dark)
          (setq my-current-theme-is-dark is-dark)
          (mapc #'disable-theme custom-enabled-themes)
          (if is-dark
              (my-select-dark-theme)
            (my-select-light-theme))))))

  (defun my-theme-follow-system ()
    "Re-enable auto-sync and immediately sync with system preference."
    (interactive)
    (setq my-theme-manual-override nil)
    (setq my-current-theme-is-dark :unknown)
    (my-sync-theme-with-system))

  (my-sync-theme-with-system)
  (when my-theme-sync-timer (cancel-timer my-theme-sync-timer))
  (setq my-theme-sync-timer (run-with-timer 3 3 'my-sync-theme-with-system)))

;;;; Undo Tree

(use-package undo-tree
  :ensure t
  :demand t
  :custom
  (undo-tree-auto-save-history nil)
  :config
  (global-undo-tree-mode))

;;;; Evil Mode

(use-package evil
  :ensure t
  :demand t
  :init
  (setq evil-want-integration t)
  (setq evil-want-keybinding nil)  ; let evil-collection handle non-editing buffers
  (setq evil-undo-system 'undo-tree)
  (setq evil-want-fine-undo t)
  (setq evil-want-C-u-scroll t)
  (setq evil-want-Y-yank-to-eol t)
  (setq evil-want-C-i-jump nil)   ; preserve TAB in org-mode
  :config
  (evil-mode 1)
  ;; Escape quits minibuffer (replaces god-mode escape behavior)
  (define-key minibuffer-local-map (kbd "<escape>") #'abort-recursive-edit)
  (define-key minibuffer-local-ns-map (kbd "<escape>") #'abort-recursive-edit)
  (define-key minibuffer-local-completion-map (kbd "<escape>") #'abort-recursive-edit)
  (define-key minibuffer-local-must-match-map (kbd "<escape>") #'abort-recursive-edit)
  ;; C-z for undo (matches other apps), emacs-state on C-\
  (define-key evil-normal-state-map (kbd "C-z") #'undo-tree-undo)
  (define-key evil-insert-state-map (kbd "C-z") #'undo-tree-undo)
  (define-key evil-insert-state-map (kbd "C-y") #'yank)
  (define-key evil-normal-state-map (kbd "C-\\") #'evil-emacs-state)
  ;; Restore Emacs C-e (end-of-line) in evil states
  (define-key evil-normal-state-map (kbd "C-e") #'end-of-line)
  (define-key evil-visual-state-map (kbd "C-e") #'end-of-line)
  (define-key evil-motion-state-map (kbd "C-e") #'end-of-line)
  (define-key evil-insert-state-map (kbd "C-e") #'end-of-line)
  ;; Avy as evil motion — enables d C-; (delete to avy target), etc.
  (define-key evil-normal-state-map (kbd "C-;") #'avy-goto-char-timer)
  (define-key evil-motion-state-map (kbd "C-;") #'avy-goto-char-timer)
  ;; C-S-h/j/k/l to move between windows, C-S-M-h/j/k/l to swap windows
  (dolist (state '(normal insert visual motion emacs))
    (evil-define-key state 'global
      (kbd "C-S-h") #'windmove-left
      (kbd "C-S-j") #'windmove-down
      (kbd "C-S-k") #'windmove-up
      (kbd "C-S-l") #'windmove-right
      (kbd "C-S-M-h") #'windmove-swap-states-left
      (kbd "C-S-M-j") #'windmove-swap-states-down
      (kbd "C-S-M-k") #'windmove-swap-states-up
      (kbd "C-S-M-l") #'windmove-swap-states-right)))

(use-package evil-collection
  :ensure t
  :after evil
  :demand t
  :config
  (evil-collection-init))

(use-package evil-surround
  :ensure t
  :after evil
  :config
  (global-evil-surround-mode 1))

(use-package evil-org
  :ensure t
  :after (evil org)
  :hook (org-mode . evil-org-mode)
  :config
  (require 'evil-org-agenda)
  (evil-org-agenda-set-keys)
  (evil-define-key 'normal org-mode-map
    (kbd "go") 'org-mark-ring-goto
    (kbd "g e") #'my-org-end-of-heading-body)
  ;; Reclaim C-S-h/j/k/l for windmove (evil-org additional theme steals them)
  (evil-define-key '(normal visual insert) 'evil-org-mode
    (kbd "C-S-h") #'windmove-left
    (kbd "C-S-j") #'windmove-down
    (kbd "C-S-k") #'windmove-up
    (kbd "C-S-l") #'windmove-right
    (kbd "C-S-M-h") #'windmove-swap-states-left
    (kbd "C-S-M-j") #'windmove-swap-states-down
    (kbd "C-S-M-k") #'windmove-swap-states-up
    (kbd "C-S-M-l") #'windmove-swap-states-right))

;;;; Custom Editing Commands

(defun my-backward-kill-word ()
  "Delete backward intelligently depending on context.
If only whitespace before point on the current line, join with the
previous line by deleting all whitespace back to the previous
non-whitespace character.  Otherwise, `backward-kill-word'."
  (interactive)
  (if (save-excursion
        (skip-chars-backward " \t" (line-beginning-position))
        (bolp))
      (delete-region (point)
                     (progn (skip-chars-backward " \t\n") (point)))
    (backward-kill-word 1)))
(global-set-key (kbd "M-DEL") #'my-backward-kill-word)

(global-set-key (kbd "M-o") #'other-window)
(global-set-key (kbd "M-i") (lambda () (interactive) (other-window -1)))
(global-set-key (kbd "M-O") #'tab-next)
(global-set-key (kbd "M-I") #'tab-previous)

(defun split-and-follow-vertically ()
  "Split window vertically and switch to new window."
  (interactive)
  (split-window-right)
  (balance-windows)
  (other-window 1))

(defun split-and-follow-horizontally ()
  "Split window horizontally and switch to new window."
  (interactive)
  (split-window-below)
  (balance-windows)
  (other-window 1))

(global-set-key (kbd "C-x 3") 'split-and-follow-vertically)
(global-set-key (kbd "C-x 2") 'split-and-follow-horizontally)

(defun kill-buffer-and-close-window (&optional arg)
  "Kill the current buffer and close the window.
With prefix ARG, prompt for a buffer to kill instead."
  (interactive "P")
  (if arg
      (call-interactively #'kill-buffer)
    (kill-this-buffer)
    (if (> (count-windows) 1)
        (delete-window)
      (switch-to-buffer (get-buffer-create "*scratch*")))))

(global-set-key (kbd "C-x k") #'kill-buffer-and-close-window)

(use-package which-key
  :ensure t
  :config (which-key-mode))

;;;; Navigation

(use-package avy
  :ensure t
  :bind ("C-;" . avy-goto-char-timer))

;; Find file at point — opens in other window to preserve current buffer
(ffap-bindings)
(setq ffap-file-finder 'find-file-other-window)
(global-set-key [s-mouse-1] (lambda (event)
                               (interactive "e")
                               (mouse-set-point event)
                               (if-let* ((filename (ffap-file-at-point)))
                                   (find-file-other-window filename)
                                 (message "No file at point"))))

;;;; Tab Bar

(use-package tab-bar
  :ensure nil
  :custom
  (tab-bar-show 1)
  (tab-bar-close-button-show t)
  (tab-bar-new-button-show nil)
  (tab-bar-new-tab-choice #'my-new-tab-default)
  :config
  (tab-bar-mode 1))

;;;; Helm

(use-package helm
  :ensure t
  :demand t
  :bind (("M-x" . helm-M-x)
         ("C-x r b" . helm-filtered-bookmarks)
         ("C-x C-f" . helm-find-files)
         :map helm-map
         ("C-z" . helm-select-action))
  :custom
  (helm-move-to-line-cycle-in-source t)
  (helm-ff-search-library-in-sexp t)
  (helm-scroll-amount 8)
  (helm-ff-file-name-history-use-recentf t)
  (helm-echo-input-in-header-line t)
  (helm-autoresize-max-height 0)
  (helm-autoresize-min-height 80)
  :config
  (global-set-key (kbd "C-c h") 'helm-command-prefix)
  (global-unset-key (kbd "C-x c"))
  (helm-autoresize-mode 1)
  (helm-mode 1))

(use-package helm-org
  :ensure t
  :after helm)

(use-package org-ql
  :ensure t
  :defer t
  :config
  (with-eval-after-load 'org-ql-view
    ;; In org-ql-search results, tweak RET and q. Use evil-define-key in
    ;; motion state so the bindings aren't shadowed by evil-collection's
    ;; bindings on org-agenda-mode-map.
    ;;   RET: keep the results buffer visible; open entry in another window.
    ;;   q:   close the popup window (not just bury), like magit does.
    (evil-define-key 'motion org-ql-view-map (kbd "RET") #'org-agenda-goto)
    (evil-define-key 'motion org-ql-view-map (kbd "q")   #'quit-window)))

(use-package helm-org-ql
  :ensure t
  :after (helm org-ql))

;;;; Spell Checking

(use-package jinx
  :ensure t
  :hook ((text-mode . jinx-mode)
         (prog-mode . jinx-mode)
         (conf-mode . jinx-mode))
  :bind (("M-$" . jinx-correct)
         ("C-M-$" . jinx-languages))
  :custom
  (jinx-languages "en_US")
  :config
  (defun my/jinx-web-mode-setup ()
    "Let jinx check all text in web-mode, not just comment/string faces."
    (when (derived-mode-p 'web-mode)
      (setq-local jinx--include-faces nil)))
  (add-hook 'jinx-mode-hook #'my/jinx-web-mode-setup)
  (setf (alist-get 'web-mode jinx-exclude-faces)
        '(web-mode-html-tag-face
          web-mode-html-tag-custom-face
          web-mode-html-tag-bracket-face
          web-mode-html-attr-name-face
          web-mode-html-attr-value-face
          web-mode-html-entity-face
          web-mode-block-control-face
          web-mode-block-delimiter-face)))

;;;; Org Mode

(use-package org
  :ensure nil
  :hook ((org-mode . org-indent-mode)
         (text-mode . turn-on-visual-line-mode)
         (text-mode . turn-on-auto-fill))
  :custom
  (org-auto-align-tags nil)
  (org-default-notes-file "~/notes/misc.org")
  (org-capture-templates
   '(("n" "Note (today's daily)" plain
      (function my-org-capture-goto-today-body)
      "%<%H:%M>: %?\n" :empty-lines-before 1)))
  (org-tags-column 0)
  (org-agenda-files (list "~/notes/"))
  (org-refile-targets '((my-org-refile-files :maxlevel . 9)))
  (org-refile-use-outline-path 'file)
  (org-outline-path-complete-in-steps nil)
  (org-startup-folded 'fold)
  (org-startup-with-inline-images t)
  (org-image-actual-width '(200))
  (org-id-link-to-org-use-id 'create-if-interactive)
  :bind (("C-c l" . my-helm-insert-org-id-link)
         ("C-c L" . org-retrofit-heading-link-to-id)
         ("C-c C-h" . helm-org-agenda-files-headings)
         ("C-c s" . org-search-current-heading)
         ("C-c B" . my-org-backlinks)
         ("C-c h" . my-org-region-to-heading-link)
         ("C-c C-S-w" . my-org-refile-to-new-file)
         ("C-c c" . org-capture))
  :config
  (require 'org-mouse)
  (require 'org-id)

  (defun my-org-end-of-heading-body ()
    "Move to the end of the current Org heading body, before subheadings."
    (interactive)
    (org-back-to-heading t)
    (let ((body-start (line-beginning-position 2)))
      (goto-char body-start)
      (if (re-search-forward org-heading-regexp nil t)
          (goto-char (match-beginning 0))
        (goto-char (point-max)))
      (skip-chars-backward " \t\n\r" body-start)
      (when (= (point) body-start)
        (forward-line -1)
        (end-of-line))))

  (define-key org-mode-map (kbd "C-c e") #'my-org-end-of-heading-body)

  ;; The built-in Org 9.7 element cache trips its own consistency checks on
  ;; large files (spurious "Org parser error ... Resetting" warnings, and
  ;; hangs / "invalid search bound" during batch edits). Disable it globally.
  ;; Set after org-element loads so its defcustom can't clobber the value.
  (with-eval-after-load 'org-element
    (setq org-element-use-cache nil))
  (setq org-element-use-cache nil)

  (defun my-org-refile-files ()
    "Return the list of org files under ~/notes, recomputed on each call."
    (directory-files-recursively "~/notes" ".*\\.org$"))

  ;; RET at the end of a list item calls `org-return', which falls through
  ;; to plain `newline'; with `electric-indent-mode' on (default), that
  ;; reindents the new blank line to the item's text column instead of
  ;; leaving it empty. Suppress just that reindent in list context.
  (defun my-org-no-electric-indent-in-list (char)
    (when (and (eq char ?\n) (org-in-item-p))
      'no-indent))

  (add-hook 'org-mode-hook
            (lambda ()
              (add-hook 'electric-indent-functions
                        #'my-org-no-electric-indent-in-list nil t)))

  ;;;; Org link multi-destination navigation
  ;;
  ;; Modifier+RET and modifier+click open org links in different destinations:
  ;;   RET / mouse-1       current window    (mouse-1 uses org's built-in handler)
  ;;   S-RET / S-mouse-1   other window
  ;;   C-RET / C-mouse-1   split right
  ;;   C-M-RET / C-M-click split below
  ;;   M-RET / M-mouse-1   new tab
  ;;   s-RET / s-mouse-1   new frame
  ;;
  ;; Key implementation notes:
  ;;
  ;; - Keyboard bindings use `<return>' not `RET': GUI Emacs generates [C-return]
  ;;   (function key symbol); (kbd "C-RET") produces the char-13 variant which
  ;;   doesn't match modifier+return events.
  ;;
  ;; - Keyboard commands use my-org-link-kbd-opener wrapped in a menu-item :filter
  ;;   (like mouse bindings) so that RET falls through in evil insert state.
  ;;   my-org-link-kbd-active-p gates the binding; the command itself handles the
  ;;   fallback when not on a link via (let ((my-org-link-nav-mode nil)) (key-binding ...)).
  ;;
  ;; - Link detection (my-org-link-at-pos-p) tries three methods: keymap text
  ;;   property (org sets org-mouse-map on link text), org-in-regexp, and
  ;;   org-element-context. my-org-link-at-point-p also checks (1+ point) because
  ;;   evil's block cursor can land on an invisible bracket just before link text.
  ;;
  ;; - Priority over evil: we use emulation-mode-map-alists (above all evil maps).
  ;;   evil-local-mode (per-buffer, runs via after-change-major-mode-hook AFTER
  ;;   org-mode-hook) also prepends evil-mode-map-alist. Fix: make the variable
  ;;   buffer-local in our mode hook AND re-prepend in evil-local-mode-hook.
  ;;   Verify ordering with: (seq-position emulation-mode-map-alists
  ;;                           'my-org-link-nav-emulation-alist) → should be 0.

  (defun my-org-open-link-with-action (action)
    "Open the org link at point in the window described by ACTION."
    (if (eq action 'current)
        (org-open-at-point)
      ;; Let org resolve the link (handles all link types uniformly), capture
      ;; the resulting buffer+position, restore windows, then place the target
      ;; in the desired window using direct window functions. display-buffer is
      ;; avoided because it deliberately does not change focus and its tab/frame
      ;; routing interacts poorly with tab-bar's window configurations.
      (let ((orig-buf (current-buffer))
            (orig-pos (point))
            target-buf target-pos)
        (save-window-excursion
          (save-excursion
            (org-open-at-point)
            (setq target-buf (current-buffer)
                  target-pos (point))))
        ;; If buffer/position didn't change the link opened something external
        ;; (browser, shell command, etc.) — side-effect already fired; done.
        (unless (and (eq target-buf orig-buf) (= target-pos orig-pos))
          (pcase action
            ('other (switch-to-buffer-other-window target-buf))
            ('right (select-window (split-window-right))
                    (switch-to-buffer target-buf))
            ('down  (select-window (split-window-below))
                    (switch-to-buffer target-buf))
            ('tab   (tab-bar-new-tab)
                    (switch-to-buffer target-buf))
            ('frame (switch-to-buffer-other-frame target-buf)))
          (goto-char target-pos)
          (when (derived-mode-p 'org-mode)
            (org-fold-show-context))))))

  (defun my-org-link-at-pos-p (pos)
    "Return non-nil if POS is on an org link.
Tries three approaches in order: keymap text property (fast), bracket-link
regex via org-in-regexp, and org-element-context parsing (slowest).  The
redundancy handles evil normal mode where the block cursor can land on folded
bracket characters that may or may not carry each property."
    (when (and pos (>= pos (point-min)) (<= pos (point-max)))
      (or (eq (get-char-property pos 'keymap) org-mouse-map)
          (save-excursion
            (goto-char pos)
            (org-in-regexp org-link-bracket-re))
          (save-excursion
            (goto-char pos)
            (eq (org-element-type (org-element-context)) 'link)))))

  (defun my-org-link-at-point-p ()
    ;; Check (point) and (1+ point): in evil normal mode the block cursor
    ;; can sit on an invisible bracket just before the visible link text,
    ;; so one of the two positions is reliably inside the link span.
    (or (my-org-link-at-pos-p (point))
        (my-org-link-at-pos-p (1+ (point)))))

  (defun my-org-link-at-click-p ()
    "Check link presence at the position of the current mouse event."
    (let ((event last-input-event))
      (and (consp event)
           (my-org-link-at-pos-p (posn-point (event-start event))))))

  (defun my-org-link-kbd-active-p ()
    "Non-nil when org-link RET-style bindings should fire.
Returns nil in evil insert state so RET falls through to ordinary
insert behavior; nil when a transient menu is active so transient's
suffix dispatch is not intercepted (otherwise hitting RET in a menu
like `gptel-menu' fails); mouse bindings are unaffected."
    (and (not (bound-and-true-p transient--prefix))
         (or (not (bound-and-true-p evil-local-mode))
             (not (eq evil-state 'insert)))))

  (defun my-org-link-opener (action)
    "Return an interactive mouse command that opens a clicked link with ACTION."
    (lambda (&optional event)
      (interactive (list last-input-event))
      (when (and (consp event) (eventp event))
        (mouse-set-point event)
        ;; Shift+click activates the region as a side effect; suppress it.
        (deactivate-mark))
      (my-org-open-link-with-action action)))

  (defun my-org-link-kbd-opener (action)
    "Return an interactive keyboard command for ACTION.
When point is on an org link, follow it with ACTION.  Otherwise look up
what the key would do without our mode active and call that — dynamic
fallback without naming any specific command."
    (lambda ()
      (interactive)
      (if (ignore-errors (my-org-link-at-point-p))
          (my-org-open-link-with-action action)
        (let ((my-org-link-nav-mode nil))
          ;; `key-binding' does not apply function-key-map translation, so a
          ;; raw [return] lookup misses bindings on "\C-m" (char 13).  Map
          ;; the function-key form to its ASCII counterpart for the lookup.
          (let* ((keys (this-command-keys-vector))
                 (translated (vconcat
                              (mapcar (lambda (k)
                                        (pcase k
                                          ('return ?\r)
                                          ('tab    ?\t)
                                          (_ k)))
                                      keys))))
            (call-interactively
             (or (key-binding translated t) #'ignore)))))))

  (defvar my-org-link-nav-hint
    "RET here · S-RET other · C-RET right · C-M-RET down · M-RET tab · s-RET frame (GUI keys)"
    "Echo-area hint shown when point is on an org link.")

  (defun my-org-link-nav-eldoc (callback &rest _)
    "Eldoc documentation function: show modifier hint when on a link."
    (when (my-org-link-at-point-p)
      (funcall callback my-org-link-nav-hint)))

  (defvar my-org-link-nav-mode-map (make-sparse-keymap)
    "Keymap for `my-org-link-nav-mode'.")

  ;; Populated with explicit define-key calls (not inside defvar) so this
  ;; section is idempotent on re-evaluation and updates the live map object.
  ;; [mouse-1]/[drag-mouse-1] are bound (not left to mouse-1-click-follows-link)
  ;; to stop stray-region creation on a link click. Stock plain-click following
  ;; runs mouse-drag-region on down-mouse-1, which sets the mark and — if the
  ;; pointer twitches mid-click — activates a region; the release then follows
  ;; the link, leaving a region from the link to the followed heading. The twitch
  ;; also turns the release into a [drag-mouse-1] event, so a plain [mouse-1]
  ;; binding alone never fires. Fix: ignore [down-mouse-1] on a link (below) so
  ;; mouse-drag-region never starts, and route both the click and drag release
  ;; through the opener, which follows the link and deactivate-marks. Trade-off:
  ;; you cannot start a text selection by dragging out of a link.
  (dolist (entry '(([mouse-1]       current)
                   ([drag-mouse-1]  current)
                   ([S-mouse-1]     other)
                   ([C-mouse-1]     right)
                   ([C-M-mouse-1]   down)
                   ([M-mouse-1]     tab)
                   ([s-mouse-1]     frame)))
    (let* ((k      (nth 0 entry))
           (action (nth 1 entry))
           (cmd    (my-org-link-opener action)))
      (define-key my-org-link-nav-mode-map k
        `(menu-item ,(format "org-link-%s" action)
                    ,cmd
                    :filter ,(lambda (c) (when (my-org-link-at-click-p) c))))))

  (dolist (entry '(("<return>"     current)
                   ("S-<return>"   other)
                   ("C-<return>"   right)
                   ("C-M-<return>" down)
                   ("M-<return>"   tab)
                   ("s-<return>"   frame)))
    (let* ((k      (kbd (nth 0 entry)))
           (action (nth 1 entry))
           (cmd    (my-org-link-kbd-opener action)))
      (define-key my-org-link-nav-mode-map k
        `(menu-item ,(format "org-link-kbd-%s" action)
                    ,cmd
                    :filter ,(lambda (c) (when (my-org-link-kbd-active-p) c))))))

  ;; Consume modifier down-events so the up-event fires cleanly.  Using ignore
  ;; (not mouse-set-point) avoids the region-activation side effect of
  ;; Shift+click; our opener calls mouse-set-point on the up-event itself.
  (dolist (down '(M-down-mouse-1 S-down-mouse-1 C-M-down-mouse-1 s-down-mouse-1))
    (define-key my-org-link-nav-mode-map (vector down) #'ignore))

  ;; Plain down-mouse-1 must only be consumed on a link (gated by :filter), so
  ;; ordinary click-to-place-point and drag-select elsewhere are untouched.
  ;; Ignoring it on a link keeps mouse-drag-region from ever setting the mark.
  (define-key my-org-link-nav-mode-map [down-mouse-1]
    `(menu-item "org-link-down-ignore" ignore
                :filter ,(lambda (c) (when (my-org-link-at-click-p) c))))

  (defvar my-org-link-nav-emulation-alist
    (list (cons 'my-org-link-nav-mode my-org-link-nav-mode-map))
    "Emulation alist giving org link nav priority over all other keymaps.")

  (define-minor-mode my-org-link-nav-mode
    "Modifier-aware navigation for org links (keyboard and mouse)."
    :keymap my-org-link-nav-mode-map)

  (defun my-org-link-nav-install-emulation ()
    "Put our emulation alist before evil's in the current buffer."
    (make-local-variable 'emulation-mode-map-alists)
    (setq emulation-mode-map-alists
          (cons 'my-org-link-nav-emulation-alist
                (delq 'my-org-link-nav-emulation-alist
                      emulation-mode-map-alists))))

  (add-hook 'my-org-link-nav-mode-hook
            (lambda ()
              (if my-org-link-nav-mode
                  (progn
                    (add-hook 'eldoc-documentation-functions
                              #'my-org-link-nav-eldoc nil t)
                    (my-org-link-nav-install-emulation)
                    (setq my-org-back-button my-org-back-button-active))
                (progn
                  (remove-hook 'eldoc-documentation-functions
                               #'my-org-link-nav-eldoc t)
                  (kill-local-variable 'emulation-mode-map-alists)
                  (setq my-org-back-button nil)))))

  ;; evil-local-mode (per-buffer) also prepends evil-mode-map-alist via setq,
  ;; running via after-change-major-mode-hook AFTER org-mode-hook finishes.
  ;; Re-prepend ours in evil-local-mode-hook so we always end up on top.
  (with-eval-after-load 'evil
    (add-hook 'evil-local-mode-hook
              (lambda ()
                (when (bound-and-true-p my-org-link-nav-mode)
                  (my-org-link-nav-install-emulation)))))

  (defun my-org-link-nav-mouse-buf-pos ()
    "Return buffer position under the mouse pointer, or nil."
    (let* ((mpos (mouse-pixel-position))
           (frame (car mpos))
           (x (cadr mpos))
           (y (cddr mpos)))
      (when (and frame (integerp x) (integerp y))
        (ignore-errors
          (posn-point (posn-at-x-y x y frame))))))

  (defun my-org-link-nav-augment-tooltip (orig-fn help-string)
    "Append modifier hint to tooltip text when hovering an org link."
    (let ((augmented
           (if (and help-string
                    (derived-mode-p 'org-mode)
                    (my-org-link-at-pos-p (my-org-link-nav-mouse-buf-pos)))
               (concat help-string "\n" my-org-link-nav-hint)
             help-string)))
      (funcall orig-fn augmented)))

  (advice-add 'tooltip-show-help :around #'my-org-link-nav-augment-tooltip)


  (add-hook 'org-mode-hook #'my-org-link-nav-mode)

  (run-with-idle-timer 2 nil
    (lambda ()
      (org-id-update-id-locations
       (directory-files-recursively "~/notes" "\\.org$"))))

  (defun my-org-refile-follow (&optional arg &rest _)
    "Jump to destination after a refile that actually moves/copies a heading."
    (when (memq arg '(nil 2 3))
      (org-refile-goto-last-stored)))
  (advice-add 'org-refile :after #'my-org-refile-follow)

  (defun my-org-refile-to-new-file (filename)
    "Refile the current subtree to a new org file under ~/notes.
Creates FILENAME (adding a .org extension if missing) and refiles
the subtree at point to its top level."
    (interactive (list (read-file-name "Refile to new file: " "~/notes/")))
    (unless (string-suffix-p ".org" filename)
      (setq filename (concat filename ".org")))
    (when (file-exists-p filename)
      (user-error "File already exists: %s" filename))
    (write-region "" nil filename)
    (org-refile nil nil (list (file-name-nondirectory filename) filename nil nil)))

  (defun org-create-missing-headings ()
    "Find all internal links in current org buffer and create missing headings.
New headings are inserted at top of file as level 1, sorted alphabetically."
    (interactive)
    (unless (derived-mode-p 'org-mode)
      (user-error "Not in org-mode buffer"))
    (let* ((ast (org-element-parse-buffer))
           (all-links '())
           (missing-headings '()))
      (org-element-map ast 'link
        (lambda (link)
          (let ((type (org-element-property :type link))
                (path (org-element-property :path link)))
            (when (and (string= type "fuzzy")
                       (string-prefix-p "*" path))
              (push (substring path 1) all-links)))))
      (dolist (heading-name all-links)
        (save-excursion
          (goto-char (point-min))
          (unless (re-search-forward
                   (format org-complex-heading-regexp-format
                           (regexp-quote heading-name))
                   nil t)
            (push heading-name missing-headings))))
      (if (not missing-headings)
          (message "No missing headings found.")
        (let ((sorted-missing (sort (delete-dups missing-headings) 'string<)))
          (when (y-or-n-p (format "Create %d missing heading%s: %s? "
                                  (length sorted-missing)
                                  (if (> (length sorted-missing) 1) "s" "")
                                  (mapconcat 'identity sorted-missing ", ")))
            (save-excursion
              (goto-char (point-min))
              (while (and (not (eobp))
                          (looking-at "^#\\+"))
                (forward-line 1))
              (dolist (heading sorted-missing)
                (unless (bolp) (insert "\n"))
                (insert "* " heading "\n")))
            (message "Created %d heading%s: %s"
                     (length sorted-missing)
                     (if (> (length sorted-missing) 1) "s" "")
                     (mapconcat 'identity sorted-missing ", ")))))))

  (defun org-convert-heading-link-to-tag ()
    "Convert links to current heading into tags.

When called on a heading:
1. Prompts for tag name
2. Adds tag to current heading
3. Finds all [[*Heading]] links in file
4. Replaces links with plain text
5. Adds tag to headings that contained links"
    (interactive)
    (save-excursion
      (org-back-to-heading t)
      (let* ((heading-text (org-get-heading t t t t))  ; Just heading text, no tags/todo
             (tag-name (read-string (format "Tag for '%s': " heading-text)))
             (link-pattern (format "\\[\\[\\*%s\\]\\]" (regexp-quote heading-text)))
             (count 0))

        ;; Add tag to current heading
        (org-set-tags (cons tag-name (org-get-tags)))

        ;; Find and replace all links to this heading
        (goto-char (point-min))
        (while (re-search-forward link-pattern nil t)
          (replace-match (format "_%s_" heading-text))
          (setq count (1+ count))

          ;; Tag the heading that contained this link
          (save-excursion
            (org-back-to-heading t)
            (let ((tags (org-get-tags)))
              (unless (member tag-name tags)
                (org-set-tags (cons tag-name tags))))))

        (message "Converted %d link(s) to tag ':%s:'" count tag-name))))

  (defvar my-helm-insert-id--recent nil
    "Session list of recently inserted org-id link headings, newest first.
Capped at 5 entries; duplicates are removed on push.")

  (defun my-helm-insert-id--link (buf pos heading &optional back-to-heading)
    "Go to POS in BUF, get-or-create an org-id, and insert an id link.
HEADING is the display text for the link.  When BACK-TO-HEADING is
non-nil, call `org-back-to-heading' before `org-id-get-create'."
    (let ((id (with-current-buffer buf
                (save-excursion
                  (goto-char pos)
                  (when back-to-heading (org-back-to-heading t))
                  (org-id-get-create)))))
      (insert (org-link-make-string (concat "id:" id) heading))
      ;; Track recently inserted headings (session-only, newest first, max 5).
      (setq my-helm-insert-id--recent
            (seq-take (cons heading (delete heading my-helm-insert-id--recent))
                      5))))

  (defun my-helm-insert-id--create-new-heading (candidate notes-dir)
    "Append CANDIDATE as a new top-level heading in misc.org under NOTES-DIR.
Creates an org-id for the new heading, then inserts an id link at point."
    (let* ((file (expand-file-name "misc.org" notes-dir))
           (buf (find-file-noselect file))
           id)
      (with-current-buffer buf
        (save-excursion
          (goto-char (point-max))
          (unless (bolp) (insert "\n"))
          (insert "* " candidate "\n")
          (forward-line -1)
          (setq id (org-id-get-create))
          (save-buffer)))
      (insert (org-link-make-string (concat "id:" id) candidate))))

  (defun my-org-backlinks--alternatives-at-point ()
    "Return a list of regex alternatives matching any link to the heading at point.
Read-only — never creates ids. Caller must already be on a heading."
    (let (alts)
      (when-let* ((id (org-id-get)))
        (push (concat "id:" (regexp-quote id)) alts))
      (when-let* ((heading (org-get-heading t t t t)))
        (unless (string-empty-p heading)
          (push (concat "\\*" (regexp-quote heading)) alts)))
      (when-let* ((cid (org-entry-get nil "CUSTOM_ID")))
        (push (concat "#" (regexp-quote cid)) alts))
      alts))

  (defun my-org-backlinks--collect-alternatives (include-ancestors include-descendants)
    "Collect all link-target regex alternatives for the current heading,
plus optionally its ancestors and descendants."
    (let (alts)
      (org-with-wide-buffer
       (org-back-to-heading t)
       (setq alts (my-org-backlinks--alternatives-at-point))
       (when include-ancestors
         (save-excursion
           (while (org-up-heading-safe)
             (setq alts (nconc (my-org-backlinks--alternatives-at-point) alts)))))
       (when include-descendants
         (let ((subtree-end (save-excursion (org-end-of-subtree t t))))
           (save-excursion
             (outline-next-heading)
             (while (< (point) subtree-end)
               (setq alts (nconc (my-org-backlinks--alternatives-at-point) alts))
               (outline-next-heading))))))
      alts))

  (defun my-org-backlinks (include-ancestors include-descendants)
    "Open an `org-ql-search' buffer of entries linking to the current heading.
With INCLUDE-ANCESTORS non-nil, also include links to ancestor headings.
With INCLUDE-DESCENDANTS non-nil, also include links to descendants
(the subtree below the current heading).

Matches all org link forms targeting a heading: `id:UUID', fuzzy
`*Heading Name', `#custom-id', and `file:…::' cross-file variants of each.

Interactively prompts for the scope: [h]eading only, +[a]ncestors,
+[d]escendants, +[b]oth."
    (interactive
     (let ((choice (read-multiple-choice
                    "Include in backlink search"
                    '((?h "heading only"   "Just the current heading")
                      (?a "+ ancestors"    "Heading and its ancestor headings")
                      (?d "+ descendants"  "Heading and its descendants (subtree)")
                      (?b "+ both"         "Heading, ancestors, and descendants")))))
       (pcase (car choice)
         (?h '(nil nil))
         (?a '(t   nil))
         (?d '(nil t))
         (?b '(t   t)))))
    (unless (derived-mode-p 'org-mode)
      (user-error "Not in an org buffer"))
    (let* ((alts (my-org-backlinks--collect-alternatives include-ancestors include-descendants))
           (root-heading (save-excursion
                           (org-back-to-heading t)
                           (org-get-heading t t t t)))
           (scope-tag (cond ((and include-ancestors include-descendants)
                             "heading+ancestors+descendants")
                            (include-ancestors  "heading+ancestors")
                            (include-descendants "heading+descendants")
                            (t                   "heading")))
           (regex (format "\\[\\[\\(?:[^]]+::\\)?\\(?:%s\\)\\(?:\\]\\[\\|\\]\\]\\)"
                          (mapconcat #'identity alts "\\|"))))
      (org-ql-search
        (org-agenda-files)
        `(regexp ,regex)
        :title (format "Backlinks [%s]: %s" scope-tag root-heading)
        :sort '(date))))

  (defun my-helm-insert-org-id-link ()
    "Insert an id-based link to an org heading using helm.
Searches all .org files in ~/notes/. Creates an org-id on the
target heading if one does not exist."
    (interactive)
    (let ((headings '())
          (notes-dir (expand-file-name "~/notes/")))
      (dolist (file (directory-files notes-dir t "\\.org$"))
        (with-current-buffer (find-file-noselect file)
          (save-excursion
            (goto-char (point-min))
            (while (re-search-forward org-outline-regexp-bol nil t)
              (let ((heading (org-get-heading t t t t))
                    (level (org-current-level))
                    (filename (file-name-nondirectory file))
                    (pos (point))
                    (buf (current-buffer)))
                (push (cons (format "[%s] %s%s"
                                    filename
                                    (make-string (* 2 (1- level)) ?\s)
                                    heading)
                           (list buf pos heading))
                      headings))))))
      (let* ((today-cell (my-org-find-or-create-today-heading))
             (today-label (format "Today's note %s"
                                  (format-time-string "<%Y-%m-%d %a>")))
             (yesterday-time (time-subtract (current-time) (seconds-to-time 86400)))
             (yesterday-cell (my-org-find-or-create-today-heading yesterday-time t))
             (yesterday-label (format "Yesterday's note %s"
                                      (format-time-string "<%Y-%m-%d %a>" yesterday-time))))
        (helm :sources
              (append
               (list
                (helm-build-sync-source "Today"
                  :candidates (list (cons today-label today-cell))
                  :action (lambda (cell)
                            (let* ((buf (car cell))
                                   (pos (cdr cell))
                                   (heading (with-current-buffer buf
                                              (save-excursion
                                                (goto-char pos)
                                                (org-get-heading t t t t)))))
                              (my-helm-insert-id--link buf pos heading)))))
               (when yesterday-cell
                 (list
                  (helm-build-sync-source "Yesterday"
                    :candidates (list (cons yesterday-label yesterday-cell))
                    :action (lambda (cell)
                              (let* ((buf (car cell))
                                     (pos (cdr cell))
                                     (heading (with-current-buffer buf
                                                (save-excursion
                                                  (goto-char pos)
                                                  (org-get-heading t t t t)))))
                                (my-helm-insert-id--link buf pos heading))))))
               (when my-helm-insert-id--recent
                 (list
                  (helm-build-sync-source "Recently linked"
                    :candidates (lambda ()
                                  ;; Filter to headings that still exist in `headings'.
                                  (let ((known (mapcar (lambda (h) (nth 3 h)) headings)))
                                    (cl-remove-if-not (lambda (h) (member h known))
                                                      my-helm-insert-id--recent)))
                    :action (lambda (heading-name)
                              (let ((choice (cl-find heading-name headings
                                                     :key (lambda (h) (nth 3 h))
                                                     :test #'string=)))
                                (when choice
                                  (my-helm-insert-id--link
                                   (nth 1 choice) (nth 2 choice) (nth 3 choice) t)))))))
               (list
                (helm-build-sync-source "Org Headings"
                  :candidates (nreverse headings)
                  :action (lambda (choice)
                            (my-helm-insert-id--link
                             (nth 0 choice) (nth 1 choice) (nth 2 choice) t)))
                (helm-build-dummy-source "Create new heading"
                  :action (lambda (candidate)
                            (my-helm-insert-id--create-new-heading
                             candidate notes-dir)))))
              :buffer "*helm org headings*"))))

  (defun org-retrofit--heading-link-element-to-id (el)
    "Convert org link element EL to an id: link, in place.
Moves point to the link's start first, so on failure point is left at the
offending link.  Handles [[*Heading]], [[#custom-id]], [[file:path::*Heading]],
and [[file:path::#custom-id]] links.  Signals `user-error' for non-heading
links or unresolvable targets.  Returns a cons (ID . HEADING)."
    (unless (eq (org-element-type el) 'link)
      (user-error "No link at point"))
    (let ((type (org-element-property :type el))
          (path (org-element-property :path el))
          (search (org-element-property :search-option el))
          (begin (org-element-property :begin el))
          target-heading target-id target-buf)
      (goto-char begin)
      (cond
       ;; [[*Heading]]
       ((and (string= type "fuzzy") (string-prefix-p "*" path))
        (setq target-buf (current-buffer)
              search path))
       ;; [[#custom-id]]
       ((string= type "custom-id")
        (setq target-buf (current-buffer)
              search (concat "#" path)))
       ;; [[file:path::*Heading]] or [[file:path::#custom-id]]
       ((and (string= type "file") search
             (or (string-prefix-p "*" search)
                 (string-prefix-p "#" search)))
        (setq target-buf
              (find-file-noselect
               (expand-file-name path
                 (file-name-directory (buffer-file-name))))))
       (t
        (user-error "Not a heading or custom-id link")))
      ;; Creating the target's id can insert a property drawer above the link,
      ;; shifting BEGIN; a marker tracks the link's real start across that edit.
      (let ((link-marker (copy-marker begin)))
        (unwind-protect
            (progn
              (with-current-buffer target-buf
                (save-excursion
                  (goto-char (point-min))
                  (if (string-prefix-p "*" search)
                      (unless (re-search-forward
                               (format org-complex-heading-regexp-format
                                       (regexp-quote (substring search 1)))
                               nil t)
                        (user-error "Heading '%s' not found" (substring search 1)))
                    (org-link-search search))
                  (org-back-to-heading t)
                  (setq target-heading (org-get-heading t t t t))
                  (setq target-id (org-id-get-create))))
              (goto-char link-marker)
              (if (looking-at org-link-bracket-re)
                  (replace-match (org-link-make-string
                                  (concat "id:" target-id) target-heading))
                (user-error "Could not parse link at point")))
          (set-marker link-marker nil)))
      (cons target-id target-heading)))

  (defun org-retrofit-heading-link-to-id ()
    "Convert the link at point to use an org-id UUID.
Handles [[*Heading]], [[#custom-id]], [[file:path::*Heading]],
and [[file:path::#custom-id]] links."
    (interactive)
    (let ((result (org-retrofit--heading-link-element-to-id
                   (org-element-context))))
      (message "Retrofitted -> [[id:%s][%s]]" (car result) (cdr result))))

  (defun org-retrofit-heading-links-in-buffer ()
    "Convert every heading-style link in the current buffer to an id: link.
Aborts on the first link whose target cannot be resolved, leaving point at
that link for investigation."
    (interactive)
    (unless (derived-mode-p 'org-mode)
      (user-error "Not in org-mode buffer"))
    ;; Converting one link can insert id drawers that shift later links, so
    ;; anchor each candidate with a marker and re-read it fresh at conversion.
    ;; The rapid sequence of in-place drawer insertions desyncs the
    ;; org-element cache, whose consistency checks then run bounded searches
    ;; that signal "Invalid search bound (wrong side of point)" (or spin in a
    ;; loop).  Disable the cache for the duration of the pass.
    (let ((org-element-use-cache nil)
          (markers '())
          (count 0))
      (org-element-map (org-element-parse-buffer) 'link
        (lambda (link)
          (let ((type (org-element-property :type link))
                (path (org-element-property :path link))
                (search (org-element-property :search-option link)))
            (when (or (and (string= type "fuzzy") (string-prefix-p "*" path))
                      (string= type "custom-id")
                      (and (string= type "file") search
                           (or (string-prefix-p "*" search)
                               (string-prefix-p "#" search))))
              (push (copy-marker (org-element-property :begin link)) markers)))))
      (setq markers (nreverse markers))
      (unwind-protect
          (condition-case err
              (dolist (marker markers)
                (goto-char marker)
                (org-retrofit--heading-link-element-to-id (org-element-context))
                (setq count (1+ count)))
            ;; On abort point sits on the offending link, which may be folded;
            ;; reveal it so the surrounding text is visible for investigation.
            (user-error
             (org-fold-show-context 'link-search)
             (signal (car err) (cdr err))))
        (dolist (marker markers) (set-marker marker nil)))
      (message "Retrofitted %d heading link%s"
               count (if (= count 1) "" "s"))))

  (defun my-org-region-to-heading-link (beg end)
    "Turn the region BEG..END into a heading and link to it via an id.
The region text is normalized (line breaks and repeated whitespace
collapsed to single spaces, edges trimmed) to form the heading title.
If a heading with that title already exists in the current buffer, link
to it instead of creating a new one. In both cases the heading gets an
org-id and the region is replaced with an [[id:...][title]] link."
    (interactive "r")
    (unless (derived-mode-p 'org-mode)
      (user-error "Not in org-mode buffer"))
    (let* ((raw (buffer-substring-no-properties beg end))
           (title (string-trim
                   (replace-regexp-in-string "[ \t\n\r]+" " " raw))))
      (when (string-empty-p title)
        (user-error "Region is empty"))
      (when (> (length title) 50)
        (user-error "Selection too long (%d chars); headings are limited to 50"
                     (length title)))
      (let (id)
        (save-excursion
          (goto-char (point-min))
          (if (re-search-forward
               (format "^\\*+[ \t]+%s[ \t]*$" (regexp-quote title)) nil t)
              ;; Existing heading: reuse (or create) its id.
              (setq id (org-id-get-create))
            ;; No such heading: create a new top-level heading at end of file.
            (goto-char (point-max))
            (unless (bolp) (insert "\n"))
            (insert "* " title "\n")
            (forward-line -1)
            (setq id (org-id-get-create))))
        ;; Replace the region with a link to the heading.
        (delete-region beg end)
        (goto-char beg)
        (insert (org-link-make-string (concat "id:" id) title))
        (message "Linked region to heading %S" title))))

  (defun org-resync-link-description ()
    "Update the description of the id-link at point to match its heading."
    (interactive)
    (let ((el (org-element-context)))
      (unless (eq (org-element-type el) 'link)
        (user-error "No link at point"))
      (let* ((type (org-element-property :type el))
             (path (org-element-property :path el))
             (begin (org-element-property :begin el)))
        (unless (string= type "id")
          (user-error "Not an id: link"))
        (let ((marker (org-id-find path 'marker)))
          (unless marker
            (user-error "Cannot find heading for ID %s" path))
          (let ((heading (org-with-point-at marker
                           (org-get-heading t t t t))))
            (goto-char begin)
            (if (looking-at org-link-bracket-re)
                (replace-match (org-link-make-string
                                (concat "id:" path) heading))
              (user-error "Could not parse link at point"))
            (message "Updated description -> %s" heading))))))

  (defun org-search-current-heading ()
    "Search for the current heading."
    (interactive)
    (org-back-to-heading t)
    (let ((heading-text (org-get-heading t t t t)))
      (goto-char (point-min))
      (isearch-resume heading-text nil nil t nil t)))

  (defun my-org-find-or-create-today-heading (&optional time no-create)
    "Find or create a date heading in ~/notes/misc.org.
TIME is an Emacs time value (default: current time). Searches for a
level-1 heading matching an inactive timestamp \\=`<YYYY-MM-DD Day>\\='.
If not found and NO-CREATE is nil, appends the heading at end-of-file
and saves. If NO-CREATE is non-nil and the heading is absent, returns nil.
Returns a cons cell (buffer . position) pointing at the heading line, or
nil when NO-CREATE is non-nil and the heading does not exist.
Does not switch the current buffer."
    (let* ((file (expand-file-name "~/notes/misc.org"))
           (date-str (format-time-string "<%Y-%m-%d %a>" (or time (current-time))))
           (date-re (concat "^\\*+ " (regexp-quote date-str)))
           (buf (find-file-noselect file)))
      (with-current-buffer buf
        (save-excursion
          (widen)
          (goto-char (point-min))
          (if (re-search-forward date-re nil t)
              (progn
                (org-back-to-heading t)
                (cons buf (point)))
            (unless no-create
              (goto-char (point-max))
              (unless (bolp) (insert "\n"))
              (insert "* " date-str "\n")
              (forward-line -1)
              (save-buffer)
              (cons buf (point))))))))

  (defun org-goto-today ()
    "Jump to today's date heading in ~/notes/misc.org.
If already visiting that file, just jump. Otherwise open it in a split.
Creates the heading if it does not yet exist."
    (interactive)
    (let* ((result (my-org-find-or-create-today-heading))
           (buf (car result))
           (pos (cdr result))
           (file (buffer-file-name buf)))
      (if (string= (buffer-file-name) file)
          nil
        (if (get-file-buffer file)
            (pop-to-buffer (get-file-buffer file))
          (find-file-other-window file)))
      (widen)
      (goto-char pos)
      (org-fold-show-entry)
      (org-fold-show-children)
      (recenter 3)))

  (defun my-org-capture-goto-today-body ()
    "Position point at the end of today's date-heading body in misc.org.
Reuses `my-org-find-or-create-today-heading'."
    (let* ((result (my-org-find-or-create-today-heading))
           (buf (car result))
           (pos (cdr result)))
      (set-buffer buf)
      (goto-char pos)
      (org-end-of-subtree t t)))

  ;; Start capture buffers in insert state so typing works immediately.
  (when (fboundp 'evil-insert-state)
    (add-hook 'org-capture-mode-hook #'evil-insert-state)))

;;;; org-tidy: hide/shrink property (and other) drawers

(use-package org-tidy
  :ensure t
  :hook (org-mode . org-tidy-mode)
  :bind (:map org-mode-map
              ("C-c t" . org-tidy-toggle))
  :custom
  ;; Per-heading property drawers: replace with a small inline glyph at the
  ;; end of the heading. Alternatives: 'fringe (bitmap in the fringe) or
  ;; 'invisible (hide completely, no marker at all).
  (org-tidy-properties-style 'inline)
  (org-tidy-properties-inline-symbol "♯")
  ;; The top-of-file property drawer (#+ block area): 'invisible or 'keep.
  (org-tidy-top-property-style 'invisible)
  ;; Disable overlay "protection": its remapped backspace/delete keymap uses
  ;; rear-advancing overlays whose boundary creeps with point as you edit, so
  ;; backspace gets hijacked ("Property drawer is protected...") nowhere near
  ;; an actual drawer. Since drawers are hidden anyway, we don't need it.
  (org-tidy-protect-overlay nil)

  ;; Re-applying tidy after a revert: reverting erases and re-inserts
  ;; buffer text, which deletes the overlays, while org-tidy-mode stays
  ;; enabled and org-tidy-overlays still references the dead
  ;; overlays. Covers both manual revert-buffer and auto-revert-mode
  ;; (e.g. after pi edits the file on disk).
  (defun ap/org-tidy-after-revert ()
    (when (and (derived-mode-p 'org-mode) org-tidy-mode)
      (org-tidy-untidy-buffer)
      (org-tidy-buffer)))
  
  (add-hook 'after-revert-hook #'ap/org-tidy-after-revert))

;;;; Obsidian Import

(use-package obsidian-import
  :ensure nil
  :init
  (defun import-obsidian-markdown--convert-with-pandoc (md-file)
    "Convert markdown file MD-FILE to org-mode format using pandoc.
Returns org-mode content as string."
    (let ((pandoc-cmd (format "pandoc -f markdown+wikilinks_title_after_pipe -t org %s"
                             (shell-quote-argument md-file t))))
      (shell-command-to-string pandoc-cmd)))

  (defun import-obsidian-markdown--fix-wikilinks (org-content)
    "Fix wikilinks in ORG-CONTENT.
Convert [[file:PAGE]] to _PAGE_
Convert [[file:PAGE][ALIAS]] to _ALIAS_ (PAGE) if different, or _ALIAS_ if same"
    (with-temp-buffer
      (insert org-content)
      (goto-char (point-min))
      ;; First handle links with aliases: [[file:PAGE][ALIAS]]
      (while (re-search-forward "\\[\\[file:\\([^]]+\\)\\]\\[\\([^]]+\\)\\]\\]" nil t)
        (let ((page (match-string 1))
              (alias (match-string 2)))
          (if (string= page alias)
              ;; If alias same as page, just show alias underlined
              (replace-match (format "_%s_" alias) t t)
            ;; If different, show both
            (replace-match (format "_%s_ (%s)" alias page) t t))))
      ;; Then handle simple links: [[file:PAGE]] -> _PAGE_
      (goto-char (point-min))
      (while (re-search-forward "\\[\\[file:\\([^]]+\\)\\]\\]" nil t)
        (let ((page (match-string 1)))
          (replace-match (format "_%s_" page) t t)))
      (buffer-string)))

  (defun import-obsidian-markdown--archive-file (md-file project-root)
    "Archive MD-FILE to .obsidian-archive/ preserving directory structure.
PROJECT-ROOT is the root directory of the project."
    (let* ((relative-path (file-relative-name md-file project-root))
           (archive-dir (expand-file-name ".obsidian-archive" project-root))
           (archive-path (expand-file-name relative-path archive-dir))
           (archive-parent-dir (file-name-directory archive-path)))
      ;; Create archive directory structure if needed
      (unless (file-exists-p archive-parent-dir)
        (make-directory archive-parent-dir t))
      ;; Handle filename conflicts by adding timestamp
      (when (file-exists-p archive-path)
        (let ((timestamp (format-time-string "%Y%m%d-%H%M%S"))
              (base-name (file-name-sans-extension archive-path))
              (extension (file-name-extension archive-path t)))
          (setq archive-path (format "%s-%s%s" base-name timestamp extension))))
      ;; Move the file
      (rename-file md-file archive-path)
      (message "Archived to: %s" (file-relative-name archive-path project-root))))

  (defun import-obsidian-markdown--insert-in-org (filename content)
    "Insert org content as child heading under current heading with FILENAME as title."
    (let* ((heading-level (condition-case nil
                              (progn
                                (org-back-to-heading t)
                                (1+ (org-current-level)))  ; One level deeper = child
                            (error 1)))
           (basename (file-name-sans-extension
                     (file-name-nondirectory filename))))
      ;; Move to end of current heading (before any subheadings)
      (condition-case nil
          (progn
            (org-back-to-heading t)
            (outline-next-heading))
        (error (goto-char (point-max))))
      ;; Insert blank line if needed
      (unless (bolp) (insert "\n"))
      ;; Insert new heading as child
      (insert (make-string heading-level ?*) " " basename "\n")
      ;; Insert content under the heading
      (insert content)
      (unless (string-suffix-p "\n" content)
        (insert "\n"))))

  (defun import-obsidian-markdown-to-org ()
    "Import Obsidian markdown file from current project to org-mode.
Uses helm to select .md file, converts to org-mode with pandoc,
fixes wikilinks to underlined text, inserts after current heading,
and archives original file to .obsidian-archive/."
    (interactive)
    (let* ((project (project-current))
           (project-root (if project
                            (project-root project)
                          (user-error "Not in a project. Use M-x project-find-file first"))))
      ;; Find all .md files in project
      (let* ((all-files (project-files project))
             (md-files (seq-filter (lambda (f) (string-suffix-p ".md" f)) all-files))
             (candidates (mapcar (lambda (f)
                                  (cons (file-relative-name f project-root) f))
                                md-files)))
        (if (not md-files)
            (message "No markdown files found in project")
          ;; Show helm selector
          (helm :sources (helm-build-sync-source "Import Markdown File"
                           :candidates candidates
                           :action '(("Import to org-mode" .
                                     (lambda (md-file)
                                       (let* ((org-content (import-obsidian-markdown--convert-with-pandoc md-file))
                                              (fixed-content (import-obsidian-markdown--fix-wikilinks org-content)))
                                         ;; Insert in current buffer
                                         (unless (derived-mode-p 'org-mode)
                                           (user-error "Current buffer must be in org-mode"))
                                         (import-obsidian-markdown--insert-in-org md-file fixed-content)
                                         ;; Archive the original file
                                         (import-obsidian-markdown--archive-file md-file project-root)
                                         (message "Imported %s" (file-name-nondirectory md-file)))))))
                :buffer "*helm import markdown*")))))

  :bind
  ("C-c i" . import-obsidian-markdown-to-org))

;;;; Development Tools

(use-package compile
  :ensure nil
  :custom
  (compilation-scroll-output t)
  :config
  (add-to-list 'display-buffer-alist
               '("\\*compilation\\*"
                 (display-buffer-reuse-window display-buffer-below-selected)
                 (window-height . 0.3)
                 (dedicated . t)))
  (defun my-compilation-auto-close (buf status)
    "Close compilation window after a delay if it succeeded.
Only applies to the *compilation* buffer, not grep or other derivatives."
    (when (and (string-match-p "finished" status)
               (equal (buffer-name buf) "*compilation*"))
      (run-at-time 1 nil
                   (lambda (b)
                     (when-let* ((win (get-buffer-window b)))
                       (delete-window win)))
                   buf)))
  (add-hook 'compilation-finish-functions #'my-compilation-auto-close))

(use-package highlight-thing
  :ensure t
  :hook (prog-mode . highlight-thing-mode))

(use-package magit
  :ensure t
  :config
  (defun my-magit-branch-read-with-prefix (orig-fun prompt &optional initial-input &rest args)
    "Add branch prefix when reading branch names in magit.
Prefix is defined by `my-magit-branch-prefix' in host-specific config."
    (if (and (boundp 'my-magit-branch-prefix)
             my-magit-branch-prefix
             (stringp prompt)
             (or (string-match-p "Name for new branch" prompt)
                 (string-match-p "named" prompt)))
        (apply orig-fun prompt my-magit-branch-prefix args)
      (apply orig-fun prompt initial-input args)))

  (advice-add 'magit-read-string-ns :around #'my-magit-branch-read-with-prefix)

  ;; Start in insert mode for commit messages
  (add-hook 'git-commit-setup-hook #'evil-insert-state)
  (advice-add 'magit-read-string-ns :around #'my-magit-branch-read-with-prefix)
  (setq magit-status-show-untracked-files 'all)

  (defun my-magit-visit-files-in-other-window ()
    "Make RET and S-RET on file and hunk sections visit in another window."
    (dolist (section-map (list magit-file-section-map magit-hunk-section-map))
      (define-key section-map (kbd "RET") #'magit-diff-visit-worktree-file-other-window)
      (define-key section-map (kbd "S-<return>") #'magit-diff-visit-file-other-window)))

  ;; evil-collection rebinds RET in these section maps when it sets up magit.
  (advice-add 'evil-collection-magit-adjust-section-bindings
              :after #'my-magit-visit-files-in-other-window)
  (my-magit-visit-files-in-other-window))

(use-package forge
  :ensure t
  :after magit
  :init
  ;; evil-collection supplies the forge bindings; avoid the magit-dispatch clash.
  (setq forge-add-default-bindings nil)
  :demand t)

(use-package dumb-jump
  :ensure t
  :custom
  (dumb-jump-force-searcher 'rg)
  :init
  (add-hook 'xref-backend-functions #'dumb-jump-xref-activate)
  :config
  ;; Hare: dumb-jump has no built-in support, so teach it .ha files + rules.
  (add-to-list 'dumb-jump-language-file-exts
               '(:language "hare" :ext "ha" :agtype nil :rgtype nil))
  (add-to-list 'dumb-jump-language-aliases-alist '("hare" . "hare"))
  (add-to-list 'dumb-jump-language-comments '(:comment "//" :language "hare"))
  (dolist (rule '((:type "function" :regex "(export\\s+)?fn\\s+JJJ\\b"
                   :tests ("fn test(x: int) void" "export fn test() void"))
                  (:type "type" :regex "(export\\s+)?type\\s+JJJ\\s*="
                   :tests ("type test = struct {" "export type test = int;"))
                  (:type "variable" :regex "(export\\s+)?(def|let|const)\\s+JJJ\\b"
                   :tests ("def test = 1;" "let test: int = 1;" "export const test = 2;"))))
    (add-to-list 'dumb-jump-find-rules
                 (append '(:language "hare" :supports ("ag" "grep" "rg" "ug" "git-grep"))
                         rule))))

;; Right-click menu (includes xref: go to definition / references / back).
(context-menu-mode 1)

(use-package go-ts-mode
  :if (memq 'go my-host-packages)
  :mode ("\\.go\\'" . go-ts-mode)
  :mode ("/go\\.mod\\'" . go-mod-ts-mode)
  :config
  (add-to-list 'treesit-language-source-alist '(go "https://github.com/tree-sitter/tree-sitter-go"))
  (add-to-list 'treesit-language-source-alist '(gomod "https://github.com/camdencheek/tree-sitter-go-mod")))

(use-package dockerfile-mode :ensure t :defer t)
(use-package yaml-mode :ensure t :defer t)
(use-package markdown-mode :ensure t :defer t)
;; requires: npm install -g @mermaid-js/mermaid-cli
(use-package markdown-mermaid :ensure t :after markdown-mode)

;;;; Index Cards
(load (expand-file-name "my-index-cards.el" user-emacs-directory) t t)

;; Loaded eagerly: web-ui's .dir-locals.el adds to `eglot-server-programs'
;; when a file opens, before any mode hook runs.
(use-package eglot
  :ensure nil
  :demand t)

(use-package typescript-ts-mode
  :if (memq 'typescript my-host-packages)
  :ensure nil
  :mode (("\\.ts\\'" . typescript-ts-mode)
         ("\\.tsx\\'" . tsx-ts-mode))
  :hook ((typescript-ts-mode tsx-ts-mode) . eglot-ensure)
  :init
  (with-eval-after-load 'treesit
    (add-to-list 'treesit-language-source-alist
                 '(typescript "https://github.com/tree-sitter/tree-sitter-typescript" "v0.23.2" "typescript/src"))
    (add-to-list 'treesit-language-source-alist
                 '(tsx "https://github.com/tree-sitter/tree-sitter-typescript" "v0.23.2" "tsx/src"))))
(use-package adaptive-wrap :ensure t :defer t)
(use-package web-mode
  :ensure t
  :mode ("\\.html\\'" . web-mode)
  :hook ((web-mode . visual-line-mode)
         (web-mode . adaptive-wrap-prefix-mode)))

;;;; LLM

(use-package gptel
  :ensure t
  :defer t
  :bind (("C-c g" . gptel-menu)
         ("C-c G" . gptel))
  :custom
  (gptel-default-mode 'org-mode)
  (gptel-org-branching-context t)        ; each org subtree = its own thread
  :config
  (when my-gptel-setup-fn
    (funcall my-gptel-setup-fn)))

;; gptel: follow heading links in org prompts.
;;
;; gptel natively follows file:/attachment:/http: links (with
;; gptel-track-media), but not id:, *Heading, or #custom-id — and even file:
;; links send the whole file rather than the linked subtree. We hook
;; gptel-prompt-transform-functions to scan the prompt buffer, resolve any
;; heading-style links, and append the linked subtrees as additional context.
;; Recurses up to `my-gptel-link-depth' (links inside expanded subtrees are
;; expanded too).  Targets are deduplicated by org-id when available, by
;; (file . pos) otherwise.

(defcustom my-gptel-link-depth 2
  "Maximum recursion depth for following heading links in gptel prompts.
0 disables; 1 expands the prompt's own links; 2 also expands links
inside expanded subtrees; etc."
  :type 'integer
  :group 'gptel)

(defun my-gptel--link-target (link)
  "Resolve LINK (an org-element link object) to (FILE . POS), or nil.
Handles id:, fuzzy *Heading, #custom-id, and file:path::*Heading or
file:path::#custom-id links."
  (let ((type   (org-element-property :type link))
        (path   (org-element-property :path link))
        (search (org-element-property :search-option link)))
    (cond
     ((equal type "id")
      (when-let* ((m (org-id-find path 'marker)))
        (prog1 (and (marker-buffer m)
                    (cons (buffer-file-name (marker-buffer m))
                          (marker-position m)))
          (set-marker m nil))))
     ((and (equal type "fuzzy") (string-prefix-p "*" path) (buffer-file-name))
      (save-excursion
        (save-restriction
          (widen) (goto-char (point-min))
          (when (re-search-forward
                 (format org-complex-heading-regexp-format
                         (regexp-quote (substring path 1)))
                 nil t)
            (cons (buffer-file-name) (match-beginning 0))))))
     ((and (equal type "custom-id") (buffer-file-name))
      (when-let* ((pos (org-find-property "CUSTOM_ID" path)))
        (cons (buffer-file-name) pos)))
     ((and (equal type "file") search
           (string-match-p "\\.org\\'" path))
      (let ((file (expand-file-name path)))
        (when (file-readable-p file)
          (with-current-buffer (find-file-noselect file)
            (save-excursion
              (save-restriction
                (widen) (goto-char (point-min))
                (cond
                 ((string-prefix-p "*" search)
                  (when (re-search-forward
                         (format org-complex-heading-regexp-format
                                 (regexp-quote (substring search 1)))
                         nil t)
                    (cons file (match-beginning 0))))
                 ((string-prefix-p "#" search)
                  (when-let* ((pos (org-find-property "CUSTOM_ID"
                                                    (substring search 1))))
                    (cons file pos)))))))))))))

(defun my-gptel--canonical-key (target)
  "Return a dedupe key for TARGET (FILE . POS), preferring org-id when present."
  (when target
    (let ((file (car target)) (pos (cdr target)))
      (or (and file (file-readable-p file)
               (with-current-buffer (find-file-noselect file)
                 (save-excursion
                   (save-restriction
                     (widen) (goto-char pos)
                     (when-let* ((id (org-id-get)))
                       (cons :id id))))))
          (cons file pos)))))

(defun my-gptel--extract-subtree (target)
  "Return the subtree at TARGET as a string, with a source banner."
  (with-current-buffer (find-file-noselect (car target))
    (save-excursion
      (save-restriction
        (widen)
        (goto-char (cdr target))
        (org-back-to-heading t)
        (let* ((heading (org-get-heading t t t t))
               (start   (point))
               (end     (save-excursion (org-end-of-subtree t t)))
               (rel     (file-relative-name
                         (or (buffer-file-name) "?") "~/")))
          (concat (format "\n;; Linked: %s :: %s\n" rel heading)
                  (buffer-substring-no-properties start end)))))))

(defun my-gptel--collect-link-targets-in-region (beg end seen)
  "Return list of new (FILE . POS) targets for links in BEG..END.
Skips targets whose canonical key is already in SEEN."
  (let (targets)
    (save-excursion
      (save-restriction
        (narrow-to-region beg end)
        (dolist (link (org-element-map (org-element-parse-buffer) 'link
                        #'identity))
          (when-let* ((tgt (my-gptel--link-target link))
                      (key (my-gptel--canonical-key tgt)))
            (unless (or (member key seen) (member tgt targets))
              (push tgt targets))))))
    (nreverse targets)))

(defun my-gptel-resolve-heading-links (&optional _info)
  "Append linked-heading subtrees to the gptel prompt buffer.
Recognizes id:, *Heading, #custom-id, and file:path::heading-anchor
links.  Recurses to `my-gptel-link-depth' levels."
  (when (and (derived-mode-p 'org-mode)
             (> my-gptel-link-depth 0))
    (let ((seen nil)
          (scan-beg (point-min))
          (scan-end (point-max))
          (depth my-gptel-link-depth)
          (banner-emitted nil))
      (while (> depth 0)
        (let ((targets (my-gptel--collect-link-targets-in-region
                        scan-beg scan-end seen)))
          (if (null targets)
              (setq depth 0)
            (dolist (tgt targets)
              (push (my-gptel--canonical-key tgt) seen))
            (goto-char (point-max))
            (unless banner-emitted
              (insert "\n\n;; ----- Linked context (followed from heading links) -----\n")
              (setq banner-emitted t))
            (let ((insert-start (point)))
              (dolist (tgt targets)
                (when-let* ((subtree (ignore-errors
                                      (my-gptel--extract-subtree tgt))))
                  (insert subtree)
                  (unless (bolp) (insert "\n"))))
              (setq scan-beg insert-start scan-end (point-max)))
            (setq depth (1- depth))))))))

(with-eval-after-load 'gptel
  (add-hook 'gptel-prompt-transform-functions
            #'my-gptel-resolve-heading-links 'append))

;;;; Lisp Development

(use-package paredit
  :ensure t
  :hook ((emacs-lisp-mode lisp-mode lisp-interaction-mode slime-repl-mode scheme-mode) . paredit-mode)
  :config
  ;; Let paredit win over evil in insert state for structural editing
  (with-eval-after-load 'evil
    (evil-define-key 'insert paredit-mode-map
      (kbd "C-k") #'paredit-kill
      (kbd "C-d") #'paredit-forward-delete)))

(use-package slime
  :if (memq 'slime my-host-packages)
  :ensure t
  :init
  (setq inferior-lisp-program "sbcl")
  :config
  (slime-setup '(slime-fancy slime-quicklisp slime-asdf))
  (load "~/quicklisp/clhs-use-local.el" 'noerror)

  (defun my-rove-report (label form)
    "Evaluate FORM (returns generalized boolean) in SLIME; report pass/fail for LABEL.
The result is shown in the echo area and logged to *Messages*."
    (slime-eval-async
        `(swank:interactive-eval ,(format "(if %s :pass :fail)" form) 1 200)
      (lambda (result)
        (if (and (stringp result) (string-match-p ":PASS" result))
            (message "%s %s" (propertize "Rove PASSED:" 'face 'success) label)
          (message "%s %s" (propertize "Rove FAILED:" 'face 'error) label)))))

  (defun my-rove-run-test-at-point ()
    "Run the Rove `deftest' surrounding point via SLIME.
Compile the form first (C-c C-c) so the latest definition is registered."
    (interactive)
    (let (name)
      (save-excursion
        (end-of-line)
        (when (re-search-backward "^(deftest[ \t\n]+\\([^ \t\n()]+\\)" nil t)
          (setq name (match-string-no-properties 1))))
      (unless name (user-error "No deftest found around point"))
      (my-rove-report
       name
       (format "(rove:run-test (find-symbol (string-upcase \"%s\") (find-package (string-upcase \"%s\"))))"
               name
               (string-remove-prefix ":" (slime-current-package))))))

  (defun my-rove-run-system ()
    "Run all Rove tests in the current buffer's package via SLIME."
    (interactive)
    (let ((pkg (string-remove-prefix ":" (slime-current-package))))
      (my-rove-report
       pkg
       (format "(rove:run-suite (find-package (string-upcase \"%s\")))" pkg))))

  (define-key slime-mode-map (kbd "C-c ,") #'my-rove-run-test-at-point)
  (define-key slime-mode-map (kbd "C-c C-,") #'my-rove-run-system))


;; --- Descender clipping fix --------------------------------------------
;; VictorMono Nerd Font's glyphs extend ~1px below the line box Emacs
;; allocates from the font's metrics. Mid-buffer this overhang is masked by
;; the line below; on the minibuffer/echo area (the frame's bottom edge) it
;; gets clipped at the frame content boundary (the descender curls of g j p
;; q y go missing). WM gaps and `line-spacing' do NOT fix this (verified);
;; only reserving space below the last line does. A small internal border
;; gives that space; it's drawn in the frame background by default, so it
;; stays invisible and adapts to light/dark themes automatically.
(add-to-list 'default-frame-alist '(internal-border-width . 5))
