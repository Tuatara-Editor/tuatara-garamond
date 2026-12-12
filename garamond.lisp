;;;; garamond.lisp --- The spaces between sentences, kept by the document itself: garamond.
;;;; Copyright (C) 2026 Michael A Jones.  GPL-3.0-or-later; see LICENSE.
;;;; Needs: Tuatara 0.90.52
;;;;
;;;; A package, not part of the editor: loaded by (load-package "garamond") in
;;;; the init file. Made from garamond (github.com/YardQuit/garamond), by
;;;; Michael A Jones; its manual (doc/manual/) says more.
;;;;
;;;; One space or two after a full stop is a property of a document, so the
;;;; document says which in its own Local Variables: block,
;;;;
;;;;   # Local Variables:
;;;;   # sentence-end-double-space: t
;;;;   # End:
;;;;
;;;; and a file that says nothing is left alone. M-x garamond-set-spacing says
;;;; which a buffer uses and offers to write it in the file; M-x
;;;; garamond-adjust-spacing does the same and makes the text match; M-x
;;;; garamond-mode, on by itself in a file that says, makes one space typed
;;;; after a sentence's end two, and the mode line says 2S or 1S. Filling and
;;;; the sentence commands follow the same spacing (*sentence-end-double-space*).
;;;;
;;;; A second space goes only where prose is written: in a text mode (Org,
;;;; Markdown, plain text and the rest), never in code, tables, links, maths or
;;;; a block's contents, as Org's parse or the language's syntax tree tells
;;;; them; in any other language, only in its comments, as its syntax tree
;;;; tells them. Where a language has a syntax tree and it is not ready, nothing
;;;; is doubled. A word whose full stop shortens it (e.g., Dr., Sept.) ends no
;;;; sentence: Tuatara's abbreviations (*sentence-abbreviations*) and your own.

(defpackage #:garamond
  (:use #:cl #:tuatara)
  (:documentation "The spaces between sentences, kept by the document itself."))

(in-package #:garamond)

;;; Settings

(define-package-setting *garamond-double-space-on-typing* t
  "Whether one space typed after a sentence's end becomes two.
It applies with \\[garamond-mode] on, in a buffer whose sentences are two
spaces apart, and is read afresh at every space typed.
- t: the one space typed becomes two.
- nil: typing is left alone; the mode line still says the spacing, in
  brackets, as (2S)."
  :values boolean)

(define-package-setting *garamond-persist* t
  "Whether \\[garamond-set-spacing] and \\[garamond-adjust-spacing] ask to write
the spacing in the file.
They ask when the whole buffer is concerned and the file does not say yet. A
file that says already is kept up to date without asking.
- t: ask.
- nil: never ask."
  :values boolean)

(define-package-setting *garamond-follow-declarations* t
  "Whether a file that says how far apart its sentences are has \\[garamond-mode]
on as it is opened.
A file says it in its Local Variables: block naming sentence-end-double-space.
- t: the mode is turned on.
- nil: the mode is left off until asked for."
  :values boolean)

(define-package-setting *garamond-mode-line* t
  "Whether the mode line says a buffer's spacing while \\[garamond-mode] is on in
it.
The spacing is 2S for two spaces between sentences, 1S for one, bracketed,
\(2S), while typing is left alone (*GARAMOND-DOUBLE-SPACE-ON-TYPING*).
- t: the spacing is said.
- nil: nothing is said."
  :values boolean)

(define-package-setting *garamond-unsuitable-modes* '(special-mode)
  "The major modes \\[garamond-mode] never runs in.
Those made from them are included: the lists, help and terminals Tuatara
makes, where nobody writes prose.
- a list of modes' names: special-mode by default.
- nil: no mode is shut out."
  :values (list-of "a mode's name"))

;;; Where a sentence ends

(defun garamond-sentence-end-at (position char-before step-back)
  "When the text before POSITION ends a sentence, a letter, a digit or a closing
bracket then . ? ! … or ‽ then any closing quotes or brackets: the position
just after its punctuation; else NIL. A list item's number (1. 10.), a number
that begins its line after any indentation, ends none. CHAR-BEFORE, a function
of a position, gives the character before it, NIL at the text's start, and
STEP-BACK the position of the character before it, so that the rule serves a
buffer (octets) and a string (indexes) alike."
  (declare (type function char-before step-back))
  (let ((p position))
    (loop for c = (funcall char-before p)
          while (and c (sentence-closing-char-p c))
          do (setf p (funcall step-back p)))
    (let ((ender (funcall char-before p)))
      (when (and ender (sentence-end-char-p ender))
        (let* ((before (funcall step-back p))
               (c (funcall char-before before)))
          (cond ((null c) nil)
                ((or (alpha-char-p c) (find c ")]}")) p)
                ((digit-char-p c)
                 (let ((at before))
                   (loop for d = (funcall char-before at)
                         while (and d (digit-char-p d))
                         do (setf at (funcall step-back at)))
                   (loop for d = (funcall char-before at)
                         while (and d (member d '(#\Space #\Tab)))
                         do (setf at (funcall step-back at)))
                   (let ((d (funcall char-before at)))
                     (and d (char/= d #\Newline) p))))))))))

(defun garamond-sentence-end-before (buffer position)
  "When the text of BUFFER before POSITION ends a sentence, a letter, a digit
or a closing bracket then . ? ! … or ‽ then any closing quotes or brackets:
the position just after its punctuation; else NIL. A list item's number (1.
10.), a number that begins its line after any indentation, ends none."
  (garamond-sentence-end-at position
                            (lambda (p) (and (plusp p) (buffer-char-before buffer p)))
                            (lambda (p) (buffer-forward-char buffer p -1))))

;;; Typing

(defun garamond-on-p (buffer)
  "True when \\[garamond-mode] is on in BUFFER."
  (buffer-local buffer :garamond))

(defun garamond-refusal (buffer)
  "Why \\[garamond-mode] cannot run in BUFFER (its major mode is one of
*GARAMOND-UNSUITABLE-MODES*), or NIL when it can."
  (let ((mode (buffer-major-mode buffer)))
    (when (some (lambda (m) (typep mode m)) *garamond-unsuitable-modes*)
      (format nil "nobody writes prose in ~(~a~)" (type-of mode)))))

(defun garamond-typed (buffer char)
  "After CHAR was typed into BUFFER: when it is a space after a sentence's end
in prose, with \\[garamond-mode] on and the sentences two spaces apart, make
the spaces there two: one more after one, those past two taken away. Not
after an abbreviation (ABBREVIATION-BEFORE-P) or a list item's
number."
  (when (and (eql char #\Space)
             (eq buffer (current-buffer))
             (garamond-on-p buffer)
             *garamond-double-space-on-typing*
             (sentence-end-double-space-p buffer))
    (let* ((end (buffer-point buffer))
           (run (loop with p = end
                      while (and (plusp p) (eql (buffer-char-before buffer p) #\Space))
                      do (decf p)
                      finally (return p)))
           (stop (garamond-sentence-end-before buffer run)))
      (when (and stop
                 (not (abbreviation-before-p buffer stop))
                 (prose-p buffer (buffer-forward-char buffer stop -1)))
        (let ((spaces (- end run)))
          (cond ((= spaces 1)
                 (delete-spans buffer (list (cons end end)) :replacements '(" ") :group t)
                 (setf (buffer-point buffer) (1+ end)))
                ((> spaces 2)
                 (delete-spans buffer (list (cons (+ run 2) end)) :group t)
                 (setf (buffer-point buffer) (+ run 2)))))))))

(define-command garamond-mode (:cursors :once)
  "Make one space typed after a sentence's end two in the current buffer, or
stop. It acts only while the buffer's sentences are two spaces apart (the mode
line says 2S; 1S while they are one apart, the mode on and waiting), only in
prose: in a text mode outside code, tables, links and maths, in any other
language only in its comments; never after an abbreviation (e.g., Dr.) or a
list item's number. A run of more spaces typed is made two. On by itself in a
file that says how far apart its sentences are, and by \\[garamond-set-spacing]
and \\[garamond-adjust-spacing]. Never in the buffers of
*GARAMOND-UNSUITABLE-MODES*. With a count, on when it is positive, off when it
is zero or less."
  (let* ((b (current-buffer)) (on (switched-by-count (garamond-on-p b))))
    (when on
      (let ((refused (garamond-refusal b)))
        (when refused (refuse "Garamond will not run here: ~a" refused))))
    (setf (buffer-local b :garamond) on)
    (message "Garamond ~:[off~;on: ~:*~a~]"
             (and on (if (sentence-end-double-space-p b)
                         "two spaces between sentences"
                         "one space between sentences, so typing is left alone")))))

(defun garamond-mode-line (editor buffer)
  "Mode line function: while \\[garamond-mode] is on in BUFFER, its spacing,
2S or 1S, bracketed while typing is left alone; nothing with
*GARAMOND-MODE-LINE* NIL."
  (declare (ignore editor))
  (when (and *garamond-mode-line* (garamond-on-p buffer))
    (if (sentence-end-double-space-p buffer)
        (if *garamond-double-space-on-typing* "2S" "(2S)")
        (if *garamond-double-space-on-typing* "1S" "(1S)"))))

;;; Saying which spacing a buffer uses

(defun garamond-declared-p (buffer)
  "True when BUFFER's file says how far apart its sentences are."
  (nth-value 1 (file-declares buffer "sentence-end-double-space")))

(defun garamond-read-spacing (whole)
  "The spacing for the command running, and whether to write it in the file,
as two values: the count when given, else asked (1 or 2, the buffer's own
offered); written when WHOLE (the whole buffer is concerned) and the buffer
has a file that says already, or *GARAMOND-PERSIST* and the answer is yes."
  (let* ((b (current-buffer))
         (now (if (sentence-end-double-space-p b) 2 1))
         (spaces (or (prefix-argument)
                     (read-whole-number "Spaces between sentences (1 or 2, ~d): " now
                                        :valid (lambda (n) (<= 1 n 2)) :refusal "1 or 2."))))
    (unless (member spaces '(1 2))
      (refuse "Sentences are 1 or 2 spaces apart, not ~a" spaces))
    (values spaces
            (and whole
                 (buffer-file b)
                 (or (garamond-declared-p b)
                     (and *garamond-persist*
                          (y-or-n-p* "Write this spacing in the file?")))))))

(defun garamond-declare (buffer spaces persist)
  "Make BUFFER's sentences SPACES apart, 1 or 2, \\[garamond-mode] on unless it
cannot run there; with PERSIST and a file, write it in the file's Local
Variables: block (the buffer left modified). How the message saying so ends."
  (when (and persist (buffer-file buffer))
    (check-writable buffer))
  (setf (sentence-end-double-space-p buffer) (= spaces 2))
  (let ((refused (garamond-refusal buffer)))
    (unless refused (setf (buffer-local buffer :garamond) t))
    (concatenate 'string
                 (if refused (format nil "; typing is left alone, ~a" refused) "")
                 (cond ((not (and persist (buffer-file buffer))) "")
                       ((not *file-local-variables*)
                        "; not written in the file, a file's own settings being off (*file-local-variables*)")
                       (t (set-file-local-setting buffer "sentence-end-double-space" (= spaces 2))
                          "; written in the file")))))

(define-command garamond-set-spacing (:cursors :once)
  "Say how many spaces, 1 or 2, are between the current buffer's sentences,
changing none of its text: filling, the sentence commands and typing
\(\\[garamond-mode], switched on) follow it. A count gives it (C-u 2), else
it is asked. When the buffer's file does not say yet, asks whether to write it
in the file's Local Variables: block, where the file keeps it from then on
\(*GARAMOND-PERSIST*); a file that says already is kept up to date. The
buffer is left modified, not saved. \\[garamond-adjust-spacing] makes the text
match as well."
  (multiple-value-bind (spaces persist) (garamond-read-spacing t)
    (let ((said (garamond-declare (current-buffer) spaces persist)))
      (message "This buffer has ~d space~:p between sentences~a" spaces said))))

(declaim (inline garamond-octets))
(defun garamond-octets (char)
  "How many octets CHAR takes in a buffer."
  (let ((code (char-code char)))
    (cond ((< code #x80) 1) ((< code #x800) 2) ((< code #x10000) 3) (t 4))))

(declaim (inline garamond-tail-key))
(defun garamond-tail-key (last-but-one last)
  "A number standing for the two characters LAST-BUT-ONE and LAST."
  (logior (ash (char-code last-but-one) 21) (char-code last)))

(defun garamond-abbreviation-tails (abbreviations)
  "A table of the last two characters of ABBREVIATIONS (as GARAMOND-TAIL-KEY gives them) to :ANY, for an
abbreviation of two characters, else to the third characters from the end; each also with its first character
capitalised, as an abbreviation is read. NIL when there is no use in it, an abbreviation being shorter."
  (let ((table (make-hash-table)))
    (dolist (abbreviation abbreviations table)
      (let ((n (length abbreviation)))
        (when (< n 2) (return nil))
        (dolist (form (list abbreviation
                            (concatenate 'string (string (char-upcase (char abbreviation 0))) (subseq abbreviation 1))))
          (let ((key (garamond-tail-key (char form (- n 2)) (char form (1- n)))))
            (cond ((= n 2) (setf (gethash key table) :any))
                  ((not (eq (gethash key table) :any)) (pushnew (char form (- n 3)) (gethash key table))))))))))

(defun garamond-abbreviation-possible-p (text stop longest tails)
  "False when the text before the index STOP of TEXT, which starts a line, cannot end in an abbreviation: its
last characters are none of an abbreviation's (TAILS, from GARAMOND-ABBREVIATION-TAILS), or the LONGEST characters
before it are all of a word, no abbreviation fitting there after a character that is none. True otherwise, which
only means that ABBREVIATION-BEFORE-P must say."
  (and (or (null tails)
           (let ((entry (and (>= stop 2)
                             (gethash (garamond-tail-key (char text (- stop 2)) (char text (1- stop))) tails))))
             (or (eq entry :any) (and entry (>= stop 3) (member (char text (- stop 3)) entry)))))
       (or (<= (- stop longest) 0)
           (loop for i from (- stop 2) downto (- stop longest)
                 thereis (not (let ((c (char text i))) (or (alphanumericp c) (char= c #\_))))))))

(defun garamond-gaps (buffer start end spaces)
  "The runs of spaces of BUFFER from START to END after a sentence's end in
prose that are not as long as they should be, each (FROM TO . WIDE) in octets,
WIDE the spaces it should have: SPACES, or one after an abbreviation
\(ABBREVIATION-BEFORE-P, as in Dr.), whose full stop ends no sentence. A
sentence's end is . ? ! … or ‽ (*SENTENCE-ENDERS*) and any closing quotes or
brackets (*SENTENCE-CLOSERS*), then spaces, then more text on the line (not a
tab, a carriage return or a line break); not after a list item's number, nor
in code, tables, links or maths (PROSE-TEST, Org's parse read once). The text
is read once from the start of START's line, the line's own text being what
the rules read back to, and gone through in one pass: O(END - START)."
  (let* ((origin (buffer-line-start buffer start))
         (text (coerce (buffer-string buffer :start origin :end end) '(simple-array character (*))))
         (size (length text))
         (prose-p (prose-test buffer))
         (abbreviations (sentence-abbreviations-in-force))
         (longest (1+ (reduce #'max abbreviations :key #'length :initial-value 0)))
         (tails (garamond-abbreviation-tails abbreviations))
         (gaps '())
         (octet origin)
         (i 0))
    (declare (type (simple-array character (*)) text) (type fixnum size octet i))
    (flet ((char-before (index) (and (plusp index) (char text (1- index))))
           (step-back (index) (1- index)))
      (loop while (< i size)
            do (let ((c (char text i)))
                 (if (not (sentence-end-char-p c))
                     (progn (incf octet (garamond-octets c)) (incf i))
                     ;; the closers, then the spaces, then a character that is none of the line's end
                     (let ((j (1+ i)) (o (+ octet (garamond-octets c))))
                       (declare (type fixnum j o))
                       (loop while (and (< j size) (sentence-closing-char-p (char text j)))
                             do (incf o (garamond-octets (char text j))) (incf j))
                       (let ((k j))
                         (declare (type fixnum k))
                         (loop while (and (< k size) (char= (char text k) #\Space)) do (incf k))
                         (if (and (> k j) (< k size) (not (member (char text k) '(#\Tab #\Return #\Newline))))
                             (let* ((to (+ o (- k j)))
                                    (stop (garamond-sentence-end-at j #'char-before #'step-back)))
                               (when stop
                                 (let* ((ender-octet (- (- o (loop for m from stop below j
                                                             sum (garamond-octets (char text m))))
                                                  (garamond-octets (char text (1- stop)))))
                                        (stop-octet (+ ender-octet (garamond-octets (char text (1- stop)))))
                                        (wide (if (and (>= ender-octet start)
                                                       (garamond-abbreviation-possible-p text stop longest tails)
                                                       (abbreviation-before-p buffer stop-octet))
                                                  1
                                                  spaces)))
                                   (when (and (>= ender-octet start) (/= (- to o) wide) (funcall prose-p ender-octet))
                                     (push (list* o to wide) gaps))))
                               (setf octet to i k))
                             (progn (incf octet (garamond-octets c)) (incf i))))))))
      (nreverse gaps))))

(define-command garamond-adjust-spacing (:cursors :once)
  "Make every run of spaces after a sentence's end in the selection, or the
whole buffer without one, 1 or 2 spaces, as one change, then say the buffer
uses that spacing as \\[garamond-set-spacing] does. A sentence's end here is
. ? ! … or ‽ after a letter, a digit or a closing bracket, with any closing
quotes or brackets, before more text on the line
\(GARAMOND-SENTENCE-END-BEFORE). After an abbreviation's full stop (e.g., Dr.)
there is always one space, as filling leaves it. Line breaks, indentation, a
list item's number and what is not prose (code, tables, links, maths) are
left as they are. A count gives the spacing, else it is asked; whether to
write it in the file is asked only for the whole buffer."
  (let* ((b (current-buffer))
         (region (selected-region b))
         (start (if region (first region) 0))
         (end (if region (second region) (buffer-size b))))
    (check-writable b)
    (unless (too-large-here-p start end "Spacing sentences")
      (multiple-value-bind (spaces persist) (garamond-read-spacing (null region))
        (let* ((gaps (garamond-gaps b start end spaces))
               (after-abbreviations (count-if (lambda (gap) (/= (cddr gap) spaces)) gaps)))
          (when gaps
            (delete-spans b (mapcar (lambda (gap) (cons (first gap) (second gap))) gaps)
                          :replacements (mapcar (lambda (gap) (make-string (cddr gap) :initial-element #\Space)) gaps)))
          (let ((said (garamond-declare b spaces persist)))
            (message "~d sentence break~:p made ~d space~:p~[~:;, ~:*~d after an abbreviation one~]~a"
                     (- (length gaps) after-abbreviations) spaces after-abbreviations said)))))))

;;; A file that says

(defun garamond-heed-declaration (buffer)
  "As BUFFER's file is opened: \\[garamond-mode] on when the file says how far
apart its sentences are and *GARAMOND-FOLLOW-DECLARATIONS* is on, unless it
cannot run there."
  (when (and *garamond-follow-declarations* (garamond-declared-p buffer) (not (garamond-refusal buffer)))
    (setf (buffer-local buffer :garamond) t)))

(defun garamond-file-mode (buffer name value)
  "For a file's own settings, `mode: garamond' (as in `-*- mode: org; mode:
garamond -*-') has \\[garamond-mode] on in BUFFER, unless it cannot run there;
true when taken."
  (when (and (string= name "mode") (stringp value) (string-equal value "garamond"))
    (unless (garamond-refusal buffer)
      (setf (buffer-local buffer :garamond) t))
    t))

(define-command garamond-follow-declarations-mode (:cursors :once)
  "Have a file that says how far apart its sentences are switch
\\[garamond-mode] on as it is opened, or stop (*GARAMOND-FOLLOW-DECLARATIONS*,
on as the package is loaded). With a count, on when it is positive, off when
it is zero or less."
  (setf *garamond-follow-declarations* (switched-by-count *garamond-follow-declarations*))
  (message "Files saying their sentence spacing ~:[no longer switch Garamond on~;switch Garamond on~]"
           *garamond-follow-declarations*))

;;; Why nothing happens

(defun garamond-diagnosis (buffer)
  "The likeliest reason for what Garamond does in BUFFER, in a sentence or two."
  (let ((declared (garamond-declared-p buffer)) (refused (garamond-refusal buffer)))
    (cond ((and (not (garamond-on-p buffer)) refused)
           (format nil "Garamond will not run here: ~a. There is nothing for it to do." refused))
          ((and (not (garamond-on-p buffer)) (not declared) (null (buffer-file buffer)))
           "This buffer has no file and nothing says its spacing: \\[garamond-set-spacing] says it here.")
          ((and (not (garamond-on-p buffer)) (not declared))
           (format nil "Nothing says this buffer's spacing, so Garamond leaves it alone. ~
                        \\[garamond-set-spacing] says it and offers to write it in the file."))
          ((not (garamond-on-p buffer))
           (if *garamond-follow-declarations*
               (format nil "The file says its spacing, and Garamond was switched off since, or the file was opened ~
                            before the package was loaded: \\[garamond-mode] switches it on.")
               (format nil "The file says its spacing, but *garamond-follow-declarations* is off, so it is not ~
                            followed: \\[garamond-follow-declarations-mode].")))
          ((not (sentence-end-double-space-p buffer))
           "Garamond is on, and this buffer's sentences are one space apart: typing is left alone.")
          ((not *garamond-double-space-on-typing*)
           "Garamond is on, and typing is left alone by *garamond-double-space-on-typing*.")
          ((not (prose-ready-p buffer))
           "Garamond is on, and this buffer's syntax tree is not ready, so no space is doubled until it is.")
          ((not (prose-buffer-p buffer))
           "Garamond is on: in this language a second space goes only in comments.")
          (t "Garamond is on: a space typed after a sentence's end in prose is made two."))))

(defun garamond-report (buffer)
  "The report \\[garamond-doctor] shows of BUFFER, written as help is (SHOW-HELP
with :FILL): the diagnosis a paragraph, the rest lines set in."
  (let ((in-force (length (sentence-abbreviations-in-force))))
    (with-output-to-string (out)
      (format out "Garamond in ~a~%~%This buffer~%" (buffer-name buffer))
      (format out "  major mode                  ~(~a~)~%" (type-of (buffer-major-mode buffer)))
      (format out "  says its spacing            ~:[no~;yes, in the file~]~%" (garamond-declared-p buffer))
      (format out "  spaces between sentences    ~d~:[  (*sentence-end-double-space*, not the file's)~;~]~%"
              (if (sentence-end-double-space-p buffer) 2 1) (garamond-declared-p buffer))
      (format out "  garamond-mode               ~:[off~;on~]~@[  (will not run here: ~a)~]~%"
              (garamond-on-p buffer) (garamond-refusal buffer))
      (format out "  a second space goes         ~a~%"
              (if (prose-buffer-p buffer) "in prose, not in code, tables, links or maths" "in comments only"))
      (format out "  the mode line says          ~a~%" (or (garamond-mode-line nil buffer) "nothing"))
      (format out "~%Settings~%")
      (format out "  *garamond-follow-declarations*     ~:[nil~;t~]~%" *garamond-follow-declarations*)
      (format out "  *garamond-double-space-on-typing*  ~:[nil~;t~]~%" *garamond-double-space-on-typing*)
      (format out "  *garamond-persist*                 ~:[nil~;t~]~%" *garamond-persist*)
      (format out "  *garamond-mode-line*               ~:[nil~;t~]~%" *garamond-mode-line*)
      (format out "  abbreviations in force             ~d (~d Tuatara's, ~d removed, ~d yours)~%"
              in-force (length *sentence-abbreviations*)
              (length *removed-sentence-abbreviations*) (length *extra-sentence-abbreviations*))
      (format out "~%Diagnosis~%~%~a~%" (garamond-diagnosis buffer)))))

(define-command garamond-doctor (:cursors :once)
  "Show in *Help* what Garamond does in the current buffer and why: whether
its file says its spacing, the spacing in force, whether \\[garamond-mode] is
on and where a second space goes, the settings, and the likeliest reason for
what is seen. \\[revert-buffer] there looks again."
  (let ((buffer (current-buffer)))
    (show-help (lambda ()
                 (if (live-buffer-p buffer)
                     (garamond-report buffer)
                     (format nil "Garamond~%~%The buffer asked about is gone.~%")))
               :fill t)))

;;; Loading

(defun install-garamond ()
  "Have typing make two spaces after a sentence's end where \\[garamond-mode]
says, a file that says its spacing switch it on, and the mode line show it."
  (pushnew 'garamond-typed *post-self-insert-functions*)
  (pushnew 'garamond-heed-declaration *file-local-taken-functions*)
  (pushnew 'garamond-file-mode *file-local-setting-functions*)
  (pushnew 'garamond-mode-line *mode-line-functions*))

(install-garamond)
