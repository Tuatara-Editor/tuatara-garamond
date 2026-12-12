;;;; test/bench.lisp --- The garamond package's speed benchmarks, run by Tuatara's speed harness.
;;;; Copyright (C) 2026 Michael A Jones.  GPL-3.0-or-later; see LICENSE.
;;;;
;;;; Run with the package loaded and Tuatara's test system, by the speed
;;;; harness (speed-env.sh TREE REPOSITORY), which gives the SPEED-...
;;;; functions used here. Prose files of invented sentences are made in the
;;;; harness' work directory, each saying its sentences are two spaces apart.
;;;; Measured: the package loaded from source and from its compiled files;
;;;; garamond-mode put in force and the spacing said; typed keys in each kind
;;;; of buffer (text, a large text, Org, a comment in code), the space after a
;;;; full stop apart, beside the same keys with the mode off; frames with the
;;;; mode line; the spacing of a whole buffer changed and undone; the
;;;; processor at rest. Each figure is a SPEED line beside its budget, with
;;;; OVER past it. The package starts no thread.

(in-package #:tuatara.tests)

(defparameter *garamond-bench-directory*
  (format nil "~a/garamond-bench/" (uiop:getenv "TUATARA_SPEED_WORK"))
  "The directory the benchmarks' prose files are made in.")

(defparameter *garamond-bench-root*
  (merge-pathnames "../" (make-pathname :name nil :type nil :defaults *load-truename*))
  "The directory of the garamond package.")

(defparameter *garamond-bench-sentences*
  #("The quick brown fox jumps over the lazy dog." "Dr. Smith said so (see p. 4)." "Is this the end?"
    "It was, e.g. the last one, and we left." "Nobody wrote \"yes\"." "A list follows." "Then rain came down.")
  "The sentences the files are made of, in turn.")

(defparameter *garamond-bench-typed* "Dr. Who said so, e.g. here. Is it? It is. Then more words follow. "
  "What is typed into each file: an abbreviation, an abbreviation inside a sentence, and three sentence ends.")

(defun garamond-bench-write (name octets &key (line "") (header "") (footer ""))
  "Write the prose file NAME in the work directory, of about OCTETS: lines of three of the invented sentences, two
spaces apart, each line starting with LINE, the file with HEADER first and FOOTER last; its path, when it is
there already with the size asked for, left as it is."
  (ensure-directories-exist *garamond-bench-directory*)
  (let ((path (format nil "~a~a" *garamond-bench-directory* name)))
    (with-open-file (out path :direction :output :if-exists :supersede :external-format :utf-8)
      (write-string header out)
      (loop with k = 0
            for count = (file-position out)
            while (< count octets)
            do (write-string line out)
               (loop repeat 3
                     for sentence = (aref *garamond-bench-sentences* (mod (incf k) (length *garamond-bench-sentences*)))
                     do (write-string sentence out)
                     do (write-string "  " out))
               (terpri out))
      (write-string footer out))
    path))

(defparameter *garamond-bench-declaration*
  (format nil "~%# Local Variables:~%# sentence-end-double-space: t~%# End:~%")
  "What a file says to have Garamond on and its sentences two spaces apart.")

(defun garamond-bench-verdict (figure budget)
  "OVER when FIGURE is past BUDGET, else empty."
  (if (> figure budget) "  OVER" ""))

(defun garamond-bench-keys (label box ms-budget &key (kib-budget 64))
  "Print the keys timed in BOX under LABEL: the slowest in MS-BUDGET, KiB a key in KIB-BUDGET, no wait."
  (destructuring-bind (&key count max kib waits &allow-other-keys) (speed-summary (car box))
    (speed-report (format nil "garamond ~a" label) (car box))
    (format t "~&SPEED   budget: max ~d ms~a, ~d KiB~a, no wait~a~@[ (only ~d keys)~]~%" ms-budget
            (garamond-bench-verdict max ms-budget) kib-budget (garamond-bench-verdict kib kib-budget)
            (if waits "  OVER" "") (and (< count 3) count))))

(defun garamond-bench-key-name (char)
  "The name of the key that types CHAR."
  (case char (#\Space "SPC") (t (string char))))

(defun garamond-bench-typing-steps (text boxes)
  "RUN-KEYS' steps typing TEXT, each key timed with its frame into the box of its kind from BOXES, a list of
four: letters and marks, a space inside a sentence, a space after an abbreviation, a space after a sentence's end."
  (loop for k from 0 below (length text)
        for char = (char text k)
        for before = (and (plusp k) (char text (1- k)))
        for box = (cond ((char/= char #\Space) (first boxes))
                        ((null before) (second boxes))
                        ((and (char= before #\.) (>= k 3) (string= "Dr." (subseq text (- k 3) k))) (third boxes))
                        ((and (char= before #\.) (>= k 5) (string= "e.g." (subseq text (- k 4) k))) (third boxes))
                        ((find before ".?!") (fourth boxes))
                        (t (second boxes)))
        append (speed-key-steps (list (garamond-bench-key-name char)) box)))

(defun garamond-bench-typing-report (label boxes)
  "Print the four kinds of typed key in BOXES (GARAMOND-BENCH-TYPING-STEPS) under LABEL."
  (loop for kind in '("letters" "space in a sentence" "space after an abbreviation" "space after a sentence")
        for box in boxes
        do (garamond-bench-keys (format nil "~a, ~a" label kind) box 8)))

(defun garamond-bench-typing (label mode-on &key (before '()) (goto "M-<"))
  "RUN-KEYS' steps typing *GARAMOND-BENCH-TYPED* three times where the keys GOTO leave point, garamond-mode on or
off, then its SPEED lines under LABEL; BEFORE steps first."
  (let ((boxes (list (list nil) (list nil) (list nil) (list nil))))
    (append before
            (list (format nil "C-u ~d M-x g a r a m o n d - m o d e RET" (if mode-on 1 0)) :tick goto :tick)
            (loop repeat 3 append (garamond-bench-typing-steps *garamond-bench-typed* boxes))
            (list (lambda () (garamond-bench-typing-report label boxes)) :tick))))

(defun garamond-bench-frames (label)
  "RUN-KEYS' steps timing frames in the current file by C-n C-p and by C-v M-v, printed under LABEL."
  (let ((lines (list nil)) (pages (list nil)))
    (append (list "M-<" :tick)
            (speed-key-steps (loop for k below 40 collect (if (evenp k) "C-n" "C-p")) lines)
            (speed-key-steps (loop for k below 20 collect (if (evenp k) "C-v" "M-v")) pages)
            (list (lambda ()
                    (garamond-bench-keys (format nil "~a frames (C-n C-p)" label) lines 8)
                    (garamond-bench-keys (format nil "~a frames (C-v M-v)" label) pages 8 :kib-budget 200))
                  :tick))))

(defun garamond-bench-in-force-steps ()
  "RUN-KEYS' steps timing garamond-mode put in force and out, the spacing said, and the doctor, in the current
file, each with its frame."
  (let ((off (list nil)) (on (list nil)) (said (list nil)) (doctor (list nil)))
    (list* "C-u 0 M-x g a r a m o n d - m o d e RET" :tick
           (append
            (loop repeat 4
                  append (speed-key-steps '("C-u 0 M-x g a r a m o n d - m o d e RET") off)
                  append (speed-key-steps '("C-u 1 M-x g a r a m o n d - m o d e RET") on))
            (loop repeat 4
                  append (speed-key-steps '("C-u 2 M-x g a r a m o n d - s e t - s p a c i n g RET") said))
            (speed-key-steps '("M-x g a r a m o n d - d o c t o r RET") doctor)
            (list "q" :tick
                  (lambda ()
                    (garamond-bench-keys "mode put out (M-x typed, the command, its frame)" off 16 :kib-budget 2048)
                    (garamond-bench-keys "mode put in force (M-x typed, the command, its frame)" on 16 :kib-budget 2048)
                    (garamond-bench-keys "spacing said (M-x typed, garamond-set-spacing, no text changed)" said 16
                                         :kib-budget 2048)
                    (garamond-bench-keys "doctor's report (M-x typed too)" doctor 16 :kib-budget 4096))
                  :tick)))))

(defvar *garamond-bench-parts* (make-hash-table)
  "For each function GARAMOND-BENCH-NOTE watches, a list of the calls so far, the milliseconds they took and the
KiB they made.")

(defparameter *garamond-bench-watched*
  '(garamond::garamond-gaps tuatara:delete-spans tuatara:abbreviation-before-p tuatara:prose-p
    tuatara:buffer-line-start)
  "The functions whose time is told apart when the spacing of a buffer is changed.")

(defun garamond-bench-note (on)
  "Have each of *GARAMOND-BENCH-WATCHED* add the calls it takes, with their milliseconds and KiB, to
*GARAMOND-BENCH-PARTS* when ON, else stop. Watching costs about a microsecond a call, which the figures include."
  (dolist (name *garamond-bench-watched*)
    (if on
        (let ((name name))
          (sb-int:encapsulate name 'bench
                              (lambda (function &rest arguments)
                                (let ((t0 (tuatara.bench::monotonic-seconds)) (b0 (tuatara.bench::bytes-consed)))
                                  (multiple-value-prog1 (apply function arguments)
                                    (let ((entry (or (gethash name *garamond-bench-parts*)
                                                     (setf (gethash name *garamond-bench-parts*) (list 0 0.0 0)))))
                                      (incf (first entry))
                                      (incf (second entry) (speed-ms t0))
                                      (incf (third entry) (round (- (tuatara.bench::bytes-consed) b0) 1024))))))))
        (sb-int:unencapsulate name 'bench))))

(defun garamond-bench-adjust-steps (label &key watched)
  "RUN-KEYS' steps making the spacing of the whole current file one space, then two again, and undoing both,
each timed with its frame; printed under LABEL. The editor's thread is held for the whole change, so the figure
is the time keys typed meanwhile would wait. With WATCHED, the functions of *GARAMOND-BENCH-WATCHED* are told
apart too, which makes every figure larger by what watching costs."
  (let ((one (list nil)) (two (list nil)) (undone (list nil)))
    (append (list (lambda () (clrhash *garamond-bench-parts*) (when watched (garamond-bench-note t))) :tick "M-<" :tick)
            (speed-key-steps '("C-u 1 M-x g a r a m o n d - a d j u s t - s p a c i n g RET") one)
            (speed-key-steps '("C-u 2 M-x g a r a m o n d - a d j u s t - s p a c i n g RET") two)
            (speed-key-steps '("C-/") undone)
            (list "C-/" :tick)
            (list (lambda ()
                    (when watched
                      (garamond-bench-note nil)
                      (format t "~&SPEED   ~a, both changes, calls / ms / KiB: ~{~(~a~) ~:d / ~,1f / ~:d~^; ~}~%" label
                              (loop for name in *garamond-bench-watched*
                                    for entry = (gethash name *garamond-bench-parts*)
                                    when entry append (cons name entry))))
                    (let ((label (format nil "~a~:[~; (functions watched)~]" label watched)))
                      (garamond-bench-keys (format nil "~a spacing made one" label) one 16 :kib-budget 1024)
                      (garamond-bench-keys (format nil "~a spacing made two" label) two 16 :kib-budget 1024)
                      (garamond-bench-keys (format nil "~a spacing change undone" label) undone 16 :kib-budget 1024)))
                  :tick))))

(defun garamond-bench-session (label path steps-function &key (width 160) (height 50))
  "Run a session on the file PATH, the steps STEPS-FUNCTION (a function of none) gives, with modal editing off as
the package's tests have it."
  (format t "~&SPEED garamond ~a: ~a, ~:d octets~%" label path (with-open-file (in path) (file-length in)))
  (let ((tuatara.defaults::*modal-editing* nil))
    (run-keys (funcall steps-function) :file path :width width :height height :keep-history nil)))

(defun garamond-bench-rest-steps ()
  "RUN-KEYS' steps for the processor at rest with the mode on."
  (list (lambda ()
          (sleep 2)
          (multiple-value-bind (rows total) (speed-cpu-at-rest 10)
            (format t "~&SPEED garamond at rest over 10 s: ~,2f % of a processor~a~%" total
                    (garamond-bench-verdict total 0))
            (loop for (name tid percent) in rows repeat 8
                  do (format t "~&SPEED   ~a (~d) ~,2f %~%" name tid percent))))
        :tick))

(let* ((*print-right-margin* 100000)
       (small (garamond-bench-write "small.txt" 100000 :footer *garamond-bench-declaration*))
       (large (garamond-bench-write "large.txt" (* 20 1024 1024) :footer *garamond-bench-declaration*))
       (org (garamond-bench-write "notes.org" 1000000 :header (format nil "* Notes~%")
                                  :footer *garamond-bench-declaration*))
       (code (garamond-bench-write "notes.py" 400000 :line "# " :header (format nil "def f():~%    pass~%")
                                                   :footer *garamond-bench-declaration*)))
  (speed-load-times "garamond" *garamond-bench-root*)
  (garamond-bench-session "text" small
                          (lambda ()
                            (append (garamond-bench-typing "mode off" nil)
                                    (garamond-bench-typing "mode on" t)
                                    (garamond-bench-frames "mode on")
                                    (garamond-bench-in-force-steps)
                                    (garamond-bench-adjust-steps "100 KB")
                                    (garamond-bench-adjust-steps "100 KB" :watched t)
                                    (garamond-bench-rest-steps))))
  (garamond-bench-session "a large text" large
                          (lambda ()
                            (append (garamond-bench-typing "20 MB, mode off" nil)
                                    (garamond-bench-typing "20 MB, mode on" t)
                                    (garamond-bench-frames "20 MB")
                                    (garamond-bench-adjust-steps "20 MB")
                                    (garamond-bench-adjust-steps "20 MB" :watched t))))
  (garamond-bench-session "Org" org
                          (lambda ()
                            (append (list "M-x o r g - m o d e RET" :tick)
                                    (garamond-bench-typing "Org 1 MB, mode off" nil :goto "M-< C-n C-e")
                                    (garamond-bench-typing "Org 1 MB, mode on" t :goto "M-< C-n C-e")
                                    (garamond-bench-adjust-steps "Org 1 MB")
                                    (garamond-bench-adjust-steps "Org 1 MB" :watched t))))
  (garamond-bench-session "comments in code" code
                          (lambda ()
                            (append (garamond-bench-typing "Python comments, mode off" nil :goto "M-< C-n C-n C-n C-e"
                                                           :before (list "M-x p y t h o n - m o d e RET" :tick))
                                    (garamond-bench-typing "Python comments, mode on" t :goto "M-< C-n C-n C-n C-e")))))
