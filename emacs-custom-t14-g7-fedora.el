;;; -*- lexical-binding: t -*-
;; Per-host custom-file for t14-g7-fedora (Fedora 44, niri).
;; Font family + :height are per-machine: this is a 1920x1200 14" panel
;; (~162 dpi, niri fractional scale 1.0). foot runs dpi-aware=yes at
;; size=8.0, so it sizes points against the real ~162 dpi panel too;
;; foot renders 8pt at ~162 dpi (~18px); Emacs (PGTK/GTK) sizes points
;; against the logical ~96 dpi. :height 110 (11pt) chosen to taste.
;; Adjust :height to taste.
(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(helm-minibuffer-history-key "M-p")
 '(inhibit-startup-screen t)
 '(org-hide-emphasis-markers t)
 '(package-selected-packages
   '(adaptive-wrap avy dockerfile-mode dumb-jump evil-collection evil-org
		   evil-surround forge god-mode gptel hare-mode
		   helm-org-ql highlight-thing jinx markdown-mermaid
		   minions org-tidy paredit slime solarized-theme
		   typescript-mode undo-tree vterm-anti-flicker-filter
		   web-mode xterm-color yaml-mode))
 '(package-vc-selected-packages 'nil)
 '(safe-local-variable-values
   '((eval setq-local xref-backend-functions
	   '(etags--xref-backend dumb-jump-xref-activate))))
 '(tab-bar-mode t)
 '(tool-bar-mode nil))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(default ((t (:inherit nil :extend nil :stipple nil :inverse-video nil :box nil :strike-through nil :overline nil :underline nil :slant normal :weight regular :height 110 :width normal :foundry "UKWN" :family "FiraCode Nerd Font Mono")))))
