# What is true today

What the app does, claim by claim. [spec.md](spec.md) says what it is to
do, and a sentence moves from there to here in the change that makes it
true.

Each item of a list on this page is a claim. It ends in a marker, a comment
the rendered page does not show, that names what keeps it true. The marker
`<!-- test: Target.function -->` names a test: the function `@Test` marks, in
a file under `Tests/Target`, which `make test` runs. The marker
`<!-- gate: scripts/check_name.sh -->` names a check that `make enforce` runs.
`make check-claims` fails on a claim with no marker, and on a marker, here or
in the README, that names a test that does not exist or a check that
`make enforce` does not run.

## Expressions

- An expression is a tree. A template (fraction, power, root, function,
  absolute value, brackets, integral, sum, product, limit, derivative) is a
  node with slots, and an empty slot holds nothing and is not a node.
  <!-- test: ExpressionCoreTests.theFixtureHoldsEveryKindOfNode -->
- Every node keeps its identity when another part of the tree changes.
  <!-- test: ExpressionCoreTests.emptyingOneSlotLeavesEveryOtherNodeWhereItWas -->
- A tree in which two nodes share an identity is not well formed. A row
  part way through being typed, such as `1 +`, is well formed.
  <!-- test: ExpressionCoreTests.anIdentityRepeatedFarApartIsFound -->
  <!-- test: ExpressionCoreTests.rowsThatDoNotReadAsMathsAreWellFormed -->
- A tree is written in one canonical encoded form, byte for byte, that each
  kind of node is held to by a committed fixture, and is read back as it was
  written; any other spelling of the same JSON is refused.
  <!-- test: ExpressionCoreTests.everyTreeWritesAsItsCaseOfTheFixture -->
  <!-- test: ExpressionCoreTests.everyCaseOfTheFixtureReadsAsItsTree -->
  <!-- test: ExpressionCoreTests.anotherSpellingOfTheSameJSONIsRefused -->
- A tree holds at most 32 templates nested and 10,000 nodes, each cell of a
  matrix counted as one, and a tree at those bounds is read, written and
  walked on a thread with a 512 KB stack.
  <!-- test: ExpressionCoreTests.aTreeAtEachBoundIsWellFormedAndOneBeyondIsNot -->
  <!-- test: ExpressionCoreTests.eachCellCountsAgainstTheNodeBound -->
  <!-- test: ExpressionCoreTests.readingWritingAndWalkingATreeAtTheBoundsFitASmallStack -->
- Every expression in the engine trial's requests, its matrices included,
  can be built as a tree.
  <!-- test: ExpressionCoreTests.everyExpressionIsBuiltAsAWellFormedTree -->
- A matrix of up to 10 rows by 10 columns is held in the tree, read and
  written as a matrix, spoken by its size and rows, and laid out as a grid
  of aligned columns in square brackets, with a clear gap between what one
  row holds and what the next does; a ragged or oversized one is refused by
  name.
  <!-- test: ExpressionCoreTests.theReaderRefusesARaggedOrOversizedMatrixByName -->
  <!-- test: ExpressionCoreTests.aMatrixOfTheLargestSizeIsHeldReadWrittenAndSpoken -->
  <!-- test: MathLayoutTests.columnsAreAlignedAndRowsShareABaseline -->
  <!-- test: MathLayoutTests.rowsOfFractionsAreAGapApartAndTheBracketsCoverThem -->
  <!-- test: MathLayoutTests.rowsOfNumbersAreSetByTheirStrutsAlone -->
  <!-- test: MathLayoutTests.aTapBetweenTwoRowsOfFractionsIsInTheNearerOne -->
- A system, two to ten equations, inequalities or chains that hold together, is
  held in the tree as rows after one brace, `{"kind":"system","row.0":[…],…}`,
  and read as `["system",…]` with its rows in order. It is a whole line: a brace
  beside or inside anything else, a row with no sign, and a `:=`, a comma or a
  brace in a row are refused, each where it is. A blank row is held, drawn, saved
  and read back, and only its reading is refused, as any empty slot's is. The
  rows start at one left, are as far apart as a matrix's, and are as tall as what
  they hold; the brace covers them all. Next-slot goes down them.
  <!-- test: ExpressionCoreTests.aSystemHoldsTwoToTenRowsBlankOrNot -->
  <!-- test: ExpressionCoreTests.aSystemWrittenWronglyIsRefusedByName -->
  <!-- test: ExpressionCoreTests.everyCaseReadsAsTheFixtureSays -->
  <!-- test: ExpressionCoreTests.theCursorGoesThroughTheRowsFromTheTopDown -->
  <!-- test: ExpressionCoreTests.backspaceLeavesASystemWithAnythingInItAndTakesABlankOne -->
  <!-- test: MathLayoutTests.theRowsStartAtOneLeftAndNoneMeetsTheNext -->
  <!-- test: MathLayoutTests.oneBraceCoversTheRowsAndStandsBeforeThem -->
  <!-- test: EditorTests.aTallBraceGrowsByItsStemsAndKeepsItsPoint -->
  <!-- test: MathLayoutTests.theRowsAreAsFarApartAsAMatrixsAre -->
  <!-- test: MathLayoutTests.aTapInARowPutsTheCursorInItAndEveryPlaceHasASpotOfItsOwn -->
- One key puts in a system and adds its rows. On an empty line it gives a brace
  with two blank rows and the cursor in the first; on a line that is one relation,
  or a chain, that is the first row, as it was, and the cursor is in the second;
  and in a row, however deep, it adds a blank one below, up to ten. Anywhere else,
  in what is typed for a name to be replaced with, and in a full brace, it is dim and a
  press changes nothing. A definition is no relation there, whether by `:=` or as
  `f(x) = x²` where that defines f, since no row defines and the lines below would
  lose f. The key is on the tab Calc, beside `f(x)`, and is drawn as a brace before two
  blank rows.
  <!-- test: KeypadTests.theBraceIsBesideTheFunctionAndDrawnWithTwoRows -->
  <!-- test: ExpressionCoreTests.theKeyPutsInASystemAndAddsARowBelowTheCursors -->
  <!-- test: ExpressionCoreTests.aLineThatIsOneRelationIsTheFirstRowAndAnyOtherTakesNoSystem -->
  <!-- test: ExpressionCoreTests.theRelationIsMovedIntoTheRowAsItIs -->
  <!-- test: ExpressionCoreTests.overASelectionItTakesNothingAway -->
  <!-- test: AppUITests.aSystemOfTwoIsTypedFromAnEmptyLineAndFromARelation -->
  <!-- test: AppUITests.theKeyIsDimWhereItWouldDoNothingAndAPressThenChangesNothing -->
  <!-- test: AppUITests.aLineThatDefinesAFunctionIsNoRowAndAnEquationOfItsValueIs -->
  <!-- test: AppUITests.nothingIsPutInPlaceOfANameAsASystem -->
- Backspace in a blank row of a system takes the row away, and the cursor goes to
  the end of the row above, or, from a blank first row, to the start of the row that
  takes its place. With two rows left the brace goes, and what the other row holds
  stays as the line, with the cursor at its end, or at its start from a blank first
  row. That line then says what it would say typed alone, so `f(x) = x` left so
  defines f. Add row and Remove row are beside the line as for a matrix, by the same
  rules, and Remove row is not offered at two rows.
  <!-- test: ExpressionCoreTests.backspaceTakesABlankRowAwayAndTheLastButOneTheSystem -->
  <!-- test: ExpressionCoreTests.theToolsAddAndRemoveARowAsTheyDoAMatrixs -->
  <!-- test: ExpressionCoreTests.everyDrawnEditGivesAWellFormedTreeAndKeepsWhatTheRowsHold -->
  <!-- test: AppUITests.theToolsAddAndRemoveARowAndSayWhatTheyDo -->
  <!-- test: AppUITests.aRowLeftAloneThatStartsAsAFunctionDoesDefinesIt -->
- The caret in a system is said by its row and how many there are, "in row 2 of 3,
  after x". VoiceOver itself has not been listened to.
  <!-- test: AppUITests.theToolsAddAndRemoveARowAndSayWhatTheyDo -->
- An edited line taller than the lines' space, as ten rows are at the largest text,
  is shown from its top, or, with its caret below that, by as little as shows the
  caret's row, as soon as a key makes it so tall. The tools beside such a line are over
  the end of the space that the caret's row is not at. `make test-ui` types a system of
  two and on to ten, at the usual text size and the largest, with each row in view above
  the keypad as it is begun, the first with the brace put in, and with the tools clear of
  the last. A line wider than its row scrolls sideways to its caret and fades at the edge
  it runs past, which says that there is more, so the brace can be out of view then: held
  there it would take the room of a term, and a row cut off after it would read as one
  that starts with + or −.
  <!-- test: AppUITests.aRowTallerThanTheListIsShownWhereItsCaretIs -->
  <!-- test: AppUITests.aCaretThatMovesInARowThatHasRoomScrollsNothing -->
  <!-- test: AppUITests.overALineThatFillsTheSpaceTheBubbleIsNotOverTheCaretsRow -->
- A chain, three sides and two of `<`, `≤`, `>` and `≥` that point the same way,
  is a whole line or a whole row of a system. The tree holds its two signs as
  typed, and it reads as the second inequality with the first as its left side:
  `1 < x ≤ 3` is `["le",["lt",1,"x"],3]`, and `3 ≥ x > 1` is
  `["gt",["ge",3,"x"],1]`, the way round it was typed. `x = y = 3`, `1 < x > 0`
  and `0 < x = 3` are refused at the second sign.
  <!-- test: ExpressionCoreTests.twoSignsThatPointOneWayMakeAChainAndNoOthersDo -->
  <!-- test: ExpressionCoreTests.onlyAChainIsTakenForOne -->
  <!-- test: ExpressionCoreTests.eachSystemAndChainDrawnAtRandomIsReadBackAsItWasWrittenAndSaved -->
- A system is spoken by its count and each row by its place, "System of 2
  equations. Row 1 of 2: x plus y equals 3. Row 2 of 2: …", as rows and not
  equations where one has an inequality's sign, and a chain as "1 is less than x,
  which is less than or equal to 3".
  <!-- test: ExpressionCoreTests.aSystemAndAChainAreSpokenSignBySignAndRowByRow -->
- With the cursor anywhere in a cell of a matrix, a row is added below its
  row and a column to the right of its column, each of empty cells, with
  the cursor at the start of the new cell, and its row or column is removed
  with what it holds; an edit that would take the matrix past 10 rows or
  10 columns, below one, or the tree past its bounds, is refused by name.
  Next-slot moves across a row of cells, then to the next row, and out
  after the last.
  <!-- test: ExpressionCoreTests.aRowIsAddedBelowAndAColumnToTheRightAndTheCursorGoesToTheNewCell -->
  <!-- test: ExpressionCoreTests.theCursorsRowOrColumnIsRemovedAndTheCursorGoesToTheCellInItsPlace -->
  <!-- test: ExpressionCoreTests.aMatrixAtTheLargestSizeTakesNoMoreRowsOrColumns -->
  <!-- test: ExpressionCoreTests.outsideAMatrixNothingIsOfferedAndInsideATemplateInACellItsMatrixIs -->
  <!-- test: ExpressionCoreTests.aRowPastTheTreesBoundsIsRefused -->
  <!-- test: ExpressionCoreTests.everyMatrixEditGivesAWellFormedTreeAndACursorInACell -->
  <!-- test: ExpressionCoreTests.nextSlotMovesAcrossARowThenToTheNextAndOutAfterTheLast -->
- A tree read back from its encoded form takes new nodes without repeating
  an identity.
  <!-- test: ExpressionCoreTests.aTreeReadBackTakesNewNodesWithoutRepeatingAnIdentity -->
- A tree written in another version of the encoded form, or holding a kind,
  a key or an identity that form does not allow, is refused, and so is an
  edit whose result would not be well formed.
  <!-- test: ExpressionCoreTests.aLaterVersionIsRefusedBeforeAnythingInItIsRead -->
  <!-- test: ExpressionCoreTests.aKindThisVersionDoesNotHaveIsRefused -->
  <!-- test: ExpressionCoreTests.aKeyTheVersionDoesNotHaveIsRefused -->
  <!-- test: ExpressionCoreTests.aRepeatedIdentityIsRefused -->
  <!-- test: ExpressionCoreTests.anIdentityOutsideItsRangeIsRefused -->
  <!-- test: ExpressionCoreTests.anEditThatWouldRepeatAnIdentityIsRefused -->
- A cursor is a slot and an offset in it. Left and right move it through
  every place in reading order, along a row and into and out of templates,
  and stay at the first and the last place.
  <!-- test: ExpressionCoreTests.eachRowOfTheTableReachesItsPlace -->
  <!-- test: ExpressionCoreTests.movingRightVisitsEveryPlaceOnceAndLeftVisitsThemBackwards -->
- Next-slot moves the cursor to the following slot of the template around
  it, and out of the template after its last slot.
  <!-- test: ExpressionCoreTests.eachRowOfTheTableReachesItsPlace -->
- No move takes the cursor to a place that is not in the tree.
  <!-- test: ExpressionCoreTests.everyMoveReachesAPlaceAndAMoveThatMovedIsUndoneByItsOpposite -->
- A digit, a decimal point, a name, a constant or an operator is inserted
  at the cursor, and a template with its slots empty and the cursor in its
  first slot.
  <!-- test: ExpressionCoreTests.eachRowOfTheTableGivesItsTreeAndCursor -->
- A template inserted over a selection holds it in the slot its kind names
  for a selection, and the cursor moves to the template's first empty slot,
  or past the template when none is empty.
  <!-- test: ExpressionCoreTests.eachRowOfTheTableGivesItsTreeAndCursor -->
- A template inserted over the operand before the cursor, as the power key
  does, holds the run of digits and decimal points ending there, or else the
  name, constant, template, factorial or angle before it, so `12` to a
  power is `12` to that power, and `30°` to a power is `30°` to it.
  <!-- test: ExpressionCoreTests.eachCaseOfTheRuleTakesItsOperand -->
  <!-- test: ExpressionCoreTests.thePowerKeyTakesTheNumberWithItsMark -->
- Every edit gives a well-formed tree within the bounds and a cursor that
  names a place in it, or is refused by name.
  <!-- test: ExpressionCoreTests.everyEditGivesAWellFormedTreeAPlaceAndLeavesOtherNodesAsTheyWere -->
  <!-- test: ExpressionCoreTests.anEditThatCannotBeMadeIsRefusedByName -->
- Backspace removes the atom or empty template before the cursor, steps
  into a template that holds anything, and at the start of a template's
  first slot removes the template and keeps what its slots held, in reading
  order, where it was, except that a matrix or a system holding anything is
  stepped out of and kept whole. Deleting a selection leaves its slot.
  <!-- test: ExpressionCoreTests.eachRowOfTheTableGivesItsTreeCursorAndEffect -->
- Typing a row of atoms and backspacing as often, or wrapping a run or the
  operand in a template other than a matrix and backspacing at the start of
  its first slot, gives back the tree there was; backspacing from the end of a tree until
  nothing is before the cursor empties it.
  <!-- test: ExpressionCoreTests.typingARowAndBackspacingAsOftenGivesBackWhatWasThere -->
  <!-- test: ExpressionCoreTests.wrappingARunAndBackspacingAtTheTemplatesFirstSlotGivesBackWhatWasThere -->
  <!-- test: ExpressionCoreTests.wrappingTheOperandAndBackspacingAtTheTemplatesFirstSlotGivesBackWhatWasThere -->
  <!-- test: ExpressionCoreTests.backspacingFromTheEndUntilNothingIsBeforeEmptiesTheTree -->
- An expression's structure is written in the prefix form
  `fixtures/trial.json` uses, in one canonical spelling, and read back byte
  for byte; a whole number of any length is held digit for digit, and a
  decimal exactly, never as a floating-point value.
  <!-- test: ExpressionCoreTests.everyCaseReadsAndWritesBackByteForByte -->
  <!-- test: ExpressionCoreTests.aWholeNumberOfAnyLengthIsHeldDigitForDigit -->
- A tree is read to its structure by the rules of one table, or refused by
  a name that says why and where, and never read to a guess; every rule and
  every refusal is a case of a reading fixture that states what each row
  must read to.
  <!-- test: ExpressionCoreTests.everyCaseReadsAsTheFixtureSays -->
  <!-- test: ExpressionCoreTests.everyRuleAndEveryRefusalHasACase -->
- Where calculators and textbooks read a row differently, as `1 ÷ 2x`, the
  row is refused unless the way it is drawn settles it.
  <!-- test: ExpressionCoreTests.everyCaseReadsAsTheFixtureSays -->
- A structure, such as an engine's result, is written as a tree with
  templates where a kind has one and brackets where reading needs them, and
  reads back as the same structure after one rule; one too large for a tree is
  refused, never cut short. The rule is that a fraction whose top is a negative
  number, or a product that starts with one, has the minus before it: −2x over
  3 is drawn and said as −(2x/3), and after a term as 1/3 − 2x/3. It holds for
  a term of a sum, a side of an equation, an inequality or a definition, an
  item between commas, a matrix's cell, and a fraction alone in the line or a
  slot. A fraction is as it was when its top is a sum, when its bottom is a
  negative number or a product that starts with one, when it is a factor, and
  when a factorial's or a degree mark is after it.
  <!-- test: ExpressionCoreTests.everyGeneratedStructureReadsBackAsItWasWritten -->
  <!-- test: ExpressionCoreTests.aFractionsSignIsDrawnAndSpokenBeforeIt -->
  <!-- test: ExpressionCoreTests.movingAFractionsSignKeepsTheValue -->
  <!-- test: ExpressionCoreTests.aStructureTooLargeForATreeIsRefusedAndNeverCutShort -->
- A selection widens one level at a time, through the number, the angle
  it is with its degree mark, and the term, side and item of its row, the
  whole slot and the template that holds it, up to the line, and every
  level of its path has a short name.
  <!-- test: ExpressionCoreTests.fromXInAnIntegralOfAFractionWideningGivesXThenTheNumeratorThenTheFractionThenTheIntegral -->
  <!-- test: ExpressionCoreTests.everyLevelHoldsTheOneBeforeItAndTheLastIsTheLine -->
  <!-- test: ExpressionCoreTests.aNumberWithItsDegreeMarkIsALevel -->
- An expression is spoken for VoiceOver as its reading means it when the
  row reads, and node by node, with "empty" for an empty slot, when it
  does not; a part that could run on into what follows is closed with an
  end word, and the cursor is spoken by its slot and what is before it. A
  minus typed before a term that `÷` divides is said before the fraction, as
  it is for an answer drawn so: `x − 3x ÷ 2` is "x minus start fraction, 3 x,
  over 2, end fraction". One typed on a fraction's own top is said there, and
  so is one before divisions so deep that the line has no room for it before
  the fraction.
  <!-- test: ExpressionCoreTests.eachRowIsSpokenAsTheTableSays -->
  <!-- test: ExpressionCoreTests.aMinusBeforeADividedTermIsSpokenBeforeTheFraction -->
  <!-- test: ExpressionCoreTests.aSignTypedOnAFractionsTopIsSpokenThere -->
  <!-- test: ExpressionCoreTests.onlyASignBeforeADivisionIsSpokenOtherwiseThanItReads -->
  <!-- test: ExpressionCoreTests.aRowTooDeepToReadIsSpokenNodeByNodeWhateverItsSign -->
  <!-- test: ExpressionCoreTests.aSignedChainOfDivisionsAtTheDepthBoundIsSpokenFromItsReading -->
  <!-- test: ExpressionCoreTests.everyTreeWithinTheBoundsIsSpokenWithoutTrapping -->
- An empty slot has suggestions for what it is likely to hold, from one
  table by the kind of its template and its role: an integral's or a
  derivative's variable is offered each name in the line, those in the
  template first, or `x` when there is none, and so is a limit's; an
  integral's limits are offered 0, 1 and ∞. A sum's and a product's variable
  is offered each name in the template, then k and n, and their limits 0, 1,
  n and ∞, less the variable; a limit's target is offered 0, ∞ and −∞. A
  suggestion typed at the cursor fills its slot. Every other empty slot is
  offered nothing, and so is a slot that holds anything, but one.
  <!-- test: ExpressionCoreTests.theTableOffersEachSlotThatHasAConventionalValueAndNoOther -->
  <!-- test: ExpressionCoreTests.aSumsAndAProductsVariableIsOfferedTheTemplatesNamesThenKAndN -->
  <!-- test: ExpressionCoreTests.aSumsAndAProductsLimitsAreOfferedZeroOneNAndInfinityLessTheirVariable -->
  <!-- test: ExpressionCoreTests.aLimitsVariableIsOfferedAsAnIntegralsAndItsTargetZeroAndBothInfinities -->
  <!-- test: ExpressionCoreTests.aVariableSlotIsOfferedTheNamesInTheLineTheTemplatesFirstOrElseX -->
  <!-- test: ExpressionCoreTests.aSlotThatHoldsAnythingOrHasNoOfferIsOfferedNothing -->
  <!-- test: ExpressionCoreTests.eachSuggestionTypedAtTheCursorFillsTheSlotWithWhatItShows -->
- The one is a limit's target. At its end, after an operand, it is offered a
  raised − and a raised +, called "from the left" and "from the right",
  until it names a side. ∞ and −∞ are not, since each is approached from one
  side only.
  <!-- test: ExpressionCoreTests.aTargetThatHoldsSomethingIsOfferedItsTwoSides -->
  <!-- test: ExpressionCoreTests.choosingASideReadsAsTheLimitFromIt -->

- The `)` key moves the cursor to just after the innermost brackets around
  it, and leaves it where it is outside every pair.
  <!-- test: ExpressionCoreTests.eachRowOfTheTableLeavesItsBrackets -->

## Angles

- Angles are radians, and there is no angle mode. A degree mark after a
  number marks it as an angle in degrees: `30°` reads as
  `["degrees",30]`, and `−30°` as −1 times `30°`. A degree mark on a name,
  a constant, brackets, a factorial or another mark, or with nothing before
  it, is refused by name, and so is a factorial of an angle.
  <!-- test: ExpressionCoreTests.theMarkIsTypedAfterANumberAndReadsAsItsAngle -->
  <!-- test: ExpressionCoreTests.everyCaseReadsAsTheFixtureSays -->
- An angle is written back as its number and the mark, and reads back as
  the same structure; an angle of anything but a number with no sign is
  not written. It is spoken in degrees, as "sine of 30 degrees", and a
  factor after it is written after `×` and said after "times".
  <!-- test: ExpressionCoreTests.anAngleIsWrittenAsTypedAndReadsBack -->
  <!-- test: ExpressionCoreTests.anAngleOfAnythingButANumberWithNoSignIsNotWritten -->
  <!-- test: ExpressionCoreTests.anAngleIsSpokenInDegrees -->
- A structure's form for the engine, `Structure.inRadians`, writes each
  angle as its number times π/180; an angle at the depth bound is then
  refused by name when it is encoded. The native arithmetic leaves an angle to the
  engine.
  <!-- test: ExpressionCoreTests.theFormForTheEngineWritesEachAngleAsItsNumberTimesPiOver180 -->
  <!-- test: ExpressionCoreTests.anAngleAtTheDepthBoundIsRefusedWhenSent -->
  <!-- test: ExpressionCoreTests.theNativeArithmeticLeavesAnAngleToTheEngine -->

## Arithmetic

- A structure made only of whole numbers, decimals, the four operations,
  negation, brackets and whole-number powers is worked out without the
  engine to an exact whole number or fraction in lowest terms, with its sign
  on the numerator; a decimal is the fraction it writes, so 0.1 + 0.2 is
  3/10, and 100! worked out by repeated multiplication has all 158 digits.
  <!-- test: ExpressionCoreTests.eachRowWorksOutAsTheTableSays -->
  <!-- test: ExpressionCoreTests.aFractionIsInLowestTermsWithItsSignOnTheNumerator -->
  <!-- test: ExpressionCoreTests.smallFractionsAgreeWithMachineArithmetic -->
  <!-- test: ExpressionCoreTests.oneHundredFactorialIsWorkedOutByRepeatedMultiplication -->
- A numerator or a denominator has at most 10,000 digits. An answer or a
  step past that is refused as too large, and a power whose exponent alone
  puts it past, as 2^(10^9) or 10^10^10, is refused before it is worked
  out; a power of 0, 1 or −1 is worked out whatever its exponent, once
  the exponent itself is worked out.
  <!-- test: ExpressionCoreTests.aNumberOverTheBoundIsTooLargeAndOneAtItIsNot -->
  <!-- test: ExpressionCoreTests.aPowerAtTheBoundIsWorkedOutAndOneBeyondIsNot -->
  <!-- test: ExpressionCoreTests.aPowerIsBoundedByItsSizeNotItsExponent -->
  <!-- test: ExpressionCoreTests.aPowerTooLargeForMemoryIsRefusedAtOnce -->
- A division by zero, and a negative power of zero, is refused by name.
  Zero to the power zero is 1.
  <!-- test: ExpressionCoreTests.eachRowWorksOutAsTheTableSays -->
  <!-- test: ExpressionCoreTests.aWholePowerIsWorkedOutAndAnyOtherNeedsTheEngine -->
- A structure with anything else in it is refused as needing the engine
  before anything is worked out, so nothing symbolic is attempted. A power
  whose exponent works out to a number that is not whole needs the engine
  too, unless a refusal met before it, from left to right, is the answer.
  <!-- test: ExpressionCoreTests.aStructureWithAnythingElseNeedsTheEngine -->
  <!-- test: ExpressionCoreTests.eachRowWorksOutAsTheTableSays -->
- A working out can be stopped by its caller between one step and the
  next, and is then refused as stopped.
  <!-- test: ExpressionCoreTests.aWorkingOutIsStoppedBetweenOneStepAndTheNextWhenItsCallerAsks -->
- An exact answer is written as a whole number or a quotient, and as a
  tree reads back to the same number.
  <!-- test: ExpressionCoreTests.anAnswerWrittenAsATreeReadsBackAsTheSameNumber -->
- An exact answer carries its forms in order: exact, then decimal, then a
  mixed number where it is a fraction above 1 or below −1. The decimal
  form is left out when it is written as the exact form is. 1/3 is `1/3`
  then `≈ 0.3333333333`; 1/4 is `1/4` then `0.25`.
  <!-- test: ExpressionCoreTests.aThirdIsExactThenApproximateAndAQuarterIsExactThenExact -->
  <!-- test: ExpressionCoreTests.eachAnswerHasTheFormsTheTableSays -->
  <!-- test: ExpressionCoreTests.aMixedNumberMakesTheNumberAgain -->
  <!-- test: ExpressionCoreTests.theDecimalFormIsLeftOutOnlyWhenItIsWrittenAsTheExactForm -->
- A decimal form shows at most 10 significant digits, one constant,
  rounded from the exact number to the nearest with a tie away from zero,
  and is marked approximate, with ≈ before its text, exactly when the
  digits shown are not the whole of the number. It is written in place
  when its first digit's power of ten is from −4 to 9, and otherwise as a
  digit, a point and the rest times a power of ten, as `≈ 9.332621544×10^157`
  for 100!.
  <!-- test: ExpressionCoreTests.eachNumberIsWrittenAsTheTableSays -->
  <!-- test: ExpressionCoreTests.everyFormIsTheNumberRoundedToTheNearestAndMarkedWhenItIsNot -->
  <!-- test: ExpressionCoreTests.oneHundredFactorialIsShownToTenSignificantDigits -->

## Layout

- A tree is laid out from font metrics passed in, and reads no font: every
  slot and node has a box that names it, and the pieces to draw are glyph
  runs, rules, radical signs, grown brackets, big operators and the boxes
  of empty slots, each with its frame, its baseline and its size.
  <!-- test: MathLayoutTests.everySlotAndNodeHasOneBox -->
  <!-- test: MathLayoutTests.everyBoxIsInsideItsParentAndEveryPieceInsideItsBox -->
- A row is set left to right on one baseline, with TeX's spaces around
  operators and relations and after a comma, none in a script, and none
  around a minus first in its row or after another operator; an operator
  after a sum, a product, an integral or a limit is spaced as after its
  body.
  <!-- test: MathLayoutTests.eachConstructHasTheFramesWorkedOutForIt -->
  <!-- test: MathLayoutTests.aRowsNodesRunLeftToRightWithoutOverlapping -->
- The name of a function longer than a letter, as `sin`, has the thin space TeX
  gives an operator after what it multiplies, a letter, a digit, a closing
  bracket, a power or another function, and in an exponent too, so `a·sin(x)`
  is not drawn as `asin(x)`. After a sign it has that sign's space, but the
  thin one after a minus that negates, as in TeX. It has none where it is
  first in its row or in brackets, and none before its own brackets. Its square
  is spaced as it is, and the caret and a touch go by the space.
  <!-- test: MathLayoutTests.aFunctionHasAThinSpaceAfterWhatItMultiplies -->
  <!-- test: MathLayoutTests.theSpaceIsKeptInAnExponent -->
  <!-- test: MathLayoutTests.aFunctionHasOnlyTheSpaceOfASignBeforeIt -->
  <!-- test: MathLayoutTests.aFunctionFirstInItsRowOrBracketsHasNoSpace -->
  <!-- test: MathLayoutTests.nothingElseOfAFunctionIsSpaced -->
  <!-- test: MathLayoutTests.theCaretAndATouchGoByTheSpace -->
- A fraction centres its numerator and denominator over a rule on the
  axis; an exponent is raised and smaller; a root grows with its radicand
  and carries its index; a sum and a product carry their limits above and
  below, a limit its variable and target below, and an integral its limits
  at its right; brackets, bars and a function's brackets grow to what they
  hold; an empty slot is a box of fixed size.
  <!-- test: MathLayoutTests.eachConstructHasTheFramesWorkedOutForIt -->
  <!-- test: MathLayoutTests.anEmptyLineIsOneEmptyBox -->
  <!-- test: MathLayoutTests.aTemplatesSlotsDoNotOverlap -->
- Nested scripts and fractions step down in size to the size of a script's
  script, and nothing is set smaller.
  <!-- test: MathLayoutTests.nestedScriptsAndFractionsStepDownToTheFloor -->
  <!-- test: MathLayoutTests.nothingIsSetBelowTheFloor -->
- A power's base is drawn in brackets unless it is empty, one number, or
  one name, constant, pair of brackets, absolute value or function; the
  body of a sum, a product, a limit or a derivative is drawn in brackets
  when it holds an operator, a relation, as `=` or `<`, or a comma outside any template.
  <!-- test: MathLayoutTests.aPowersBaseIsBracketedUnlessItIsOneOperand -->
  <!-- test: MathLayoutTests.aBodyIsBracketedWhenItHoldsAnOperator -->
- The same tree gives the same layout, whatever identities its nodes
  carry, and a tree at the bounds is laid out whole.
  <!-- test: MathLayoutTests.theSameTreeGivesTheSameLayoutWhateverItsIdentities -->
  <!-- test: MathLayoutTests.aTreeAtEachBoundIsLaidOutWhole -->
- Every cursor place has a caret in its slot: midway between two nodes,
  at the ends of a row, and in the middle of an empty slot's box. Every
  slot and node reports its frame.
  <!-- test: MathLayoutTests.aPlaceBetweenTwoNodesIsMidwayAndAnEmptySlotsIsInItsMiddle -->
  <!-- test: MathLayoutTests.everyPlaceHasACaretInItsSlotAndNoOtherCursorHasOne -->
  <!-- test: MathLayoutTests.everySlotAndNodeReportsItsFrame -->
- A point maps to the place whose caret is nearest it, and the middle of
  each place's caret maps back to that place.
  <!-- test: MathLayoutTests.eachPointOfEachGridMapsToItsPlace -->
  <!-- test: MathLayoutTests.hitTestingACaretGivesBackItsPlace -->
  <!-- test: MathLayoutTests.aPointFarOutsideMapsToTheNearestEnd -->
- Where the model gives two places at one spot, as before `x²` and before
  its `x`, or after `Σ k` and after its `k`, the place in the slot is drawn
  a step of a twentieth of an em inside it, so a point is mapped by the
  side of the step it is on; where templates pile up at one edge, each
  level's step is half the one around it, down to a floor, and every place
  of a tree within the bounds keeps its own x.
  <!-- test: MathLayoutTests.thePlaceBeforeAPowerAndBeforeItsBaseAreABandApart -->
  <!-- test: MathLayoutTests.thePlaceAfterASumAndAfterItsBodyAreABandApart -->
  <!-- test: MathLayoutTests.placesPiledAtOneEdgeAreToldApart -->

## Operations

- What can be done to a selection is one table: simplify, expand, factor,
  partial fractions, solve, differentiate, integrate, limit, sum, product,
  series, substitute and approximate, and on a matrix determinant, inverse,
  transpose, eigenvalues and row reduction, each with the name its badge shows, what it applies to, what
  it takes beside the selection, and a worked example; an operation with no
  example fails a test. Each example is offered on its own input, and its
  input and result are written as trees that read
  back the same.
  <!-- test: OperationsTests.theTableHoldsTheFirstOperationsEachOnceInOrder -->
  <!-- test: OperationsTests.everyOperationHasAWorkedExample -->
  <!-- test: OperationsTests.eachExampleIsOfferedOnItsOwnInputWithAllItsArgumentsButAReplacement -->
  <!-- test: OperationsTests.eachExamplesInputAndResultAreWrittenAsTreesThatReadBack -->
- Partial fractions is offered on a quotient, once for each name free in
  it. Substitute is offered on an expression, once for each name free in
  it, and asks for what goes in place of the name, which no selection
  gives.
  <!-- test: OperationsTests.aQuotientIsOfferedPartialFractionsOnceForEachFreeNameAndNothingElseIs -->
  <!-- test: OperationsTests.substituteIsOfferedOnceForEachFreeNameAndAsksForItsReplacement -->
- A limit, from both sides or from one, a sum or a product is offered the
  operation that works it out.
  An expression that is more than a lone name is offered a series in each
  name free in it, about 0, up to the name's sixth power.
  <!-- test: OperationsTests.aLimitASumOrAProductIsOfferedTheOperationThatWorksItOut -->
  <!-- test: OperationsTests.seriesIsOfferedOnceForEachFreeNameAndAsksForTheSixthPower -->
- A square matrix is offered determinant, inverse, transpose, eigenvalues
  and row reduction, and a matrix of any other shape transpose and row
  reduction. A sum or a product of matrices is offered the ordinary
  operations, which work it out.
  <!-- test: OperationsTests.aSquareMatrixIsOfferedEveryMatrixOperationAndAnyOtherOnlyThoseOfAnyShape -->
  <!-- test: OperationsTests.aSumOrAProductOfMatricesIsOfferedTheOrdinaryOperations -->
- A selection is offered the operations that apply to what it means, in
  the table's order, but for Approximate, which comes first for a number, and one
  that takes a variable once for each name free
  in it, in the order the names first appear, as "Solve for y" and then
  "Solve for x" on `2y + 3x = 8`. A name bound by a definite integral, a
  sum, a product or a limit is not offered, and a selection that does not
  read is offered nothing.
  <!-- test: OperationsTests.approximateIsOfferedFirstWhereNoNameIsFreeAndAsksForTenSignificantDigits -->
  <!-- test: OperationsTests.anOperationThatTakesAVariableIsOfferedOnceForEachFreeNameInTheOrderTheyFirstAppear -->
  <!-- test: OperationsTests.badgesComeInTheTablesOrderAndThenTheOrderTheNamesFirstAppear -->
  <!-- test: OperationsTests.aBoundVariableIsNotOffered -->
  <!-- test: OperationsTests.aSelectionWithNoMeaningIsOfferedNothing -->
- A system whose every row is an equation is offered Solve and nothing else, once, for the
  letters one rule picks, which gives each row one of its own: (1) a letter alone on the left of a row, one for each row; (2) then x, y
  and z, while a row that holds one has none of its own; (3) then other letters, until there are
  as many as rows, the first in each row with none of its own yet and then in the order
  they come. So `x + y = s, x − y = d` is for x and y, `y = m·x + c, y = 0` for x and y, and
  `y = 2x + c, c = 3` for y and c. A letter with a value above is a number, and is not picked.
  The rule is held to sixty systems, with what is wanted of each written down before there
  was a rule. It gives that for 56, and for the other four what it does give is written
  beside: `x + y + z + w = 10, x − y = 2, z = w` leaves w a letter, `Q = a − b·P, Q = c + d·P`
  is for Q and c, not Q and P, `T − m·g = m·a, M·g − T = M·a` for T and M, not T and a, and
  `x = v·t, y = 0, y = h − 5t²` for x, y and h, not t.
  <!-- test: OperationsTests.theRulePicksWhatAPersonWants -->
  <!-- test: OperationsTests.theyComeInTheOrderAnAnswerIsWritten -->
  <!-- test: OperationsTests.eachRowHasAnUnknownOfItsOwn -->
  <!-- test: OperationsTests.aLetterWithAValueAboveIsNotFound -->
  <!-- test: OperationsTests.tenRowsHaveTen -->
  <!-- test: OperationsTests.aSystemOfEquationsIsOfferedSolveAloneForWhatItIsSolvedFor -->
- A system can be solved for any of its letters that has no value above, one or more, and for
  nothing else.
  <!-- test: OperationsTests.aSystemCanBeSolvedForAnyOfItsLetters -->
  <!-- test: WorksheetTests.anOfferForWhatTheSystemHasNotIsRefused -->

## Engine

- The engine is reached through one interface: a request is an operation
  of the table, the structure it acts on and its arguments; a result is one
  or more forms, each exact or approximate, and how it was checked;
  without a result there is a sentence from a fixed table, which an engine
  names by its key, and a key the table does not have is said as "This
  could not be worked out.", so no engine's message is shown. With the
  scripted engine that stands in for the real one in the tests, every
  worked example of the operation table gives its result through it.
  <!-- test: EngineInterfaceTests.everyExampleGivesItsResult -->
  <!-- test: EngineInterfaceTests.aKeyTheTableDoesNotHaveIsSaidAsTheGeneralSentence -->
  <!-- test: EngineInterfaceTests.everySentenceOfTheTableIsOneLineThatStartsWithACapitalAndEndsWithAFullStop -->
  <!-- test: EngineInterfaceTests.aFailureIsTheEnginesSentence -->
- The engine is given one request at a time, in the order they were made,
  and a request made while it loads waits until it has loaded.
  <!-- test: EngineInterfaceTests.requestsAreGivenToTheEngineOneAtATimeInTheOrderTheyWereSubmitted -->
  <!-- test: EngineInterfaceTests.aRequestWaitsForTheEngineToLoad -->
  <!-- test: EngineInterfaceTests.aRequestMadeWhileLoadingOrAfterLoadingFailedThrowsTheSentence -->
- A request can be cancelled, and a newer request for the same owner
  supersedes the older. One that had not reached the engine never does;
  one that had is stopped before the engine takes the next; neither is
  given a result.
  <!-- test: EngineInterfaceTests.aRequestCancelledBeforeItsTurnEndsAtOnceAndIsNeverGivenToTheEngine -->
  <!-- test: EngineInterfaceTests.theEngineStopsASupersededRequestBeforeItIsGivenTheNext -->
  <!-- test: EngineInterfaceTests.aResultTheEngineFinishesAfterACancelIsNotGivenAndTheNextWaitsForIt -->
  <!-- test: EngineInterfaceTests.eachRequestEndsOnceInTurnAndOnlyAsItsCancelsAndOwnersAllow -->
- A request whose structure is past the encoded form's bounds, or without
  an argument for each of its operation's parameters, is refused with a
  sentence, and never reaches the engine.
  <!-- test: EngineInterfaceTests.aRequestPastTheBoundsIsRefusedWithASentenceAndTheEngineTakesTheNext -->
  <!-- test: EngineInterfaceTests.aRequestPastTheBoundsNeverReachesTheEngine -->
  <!-- test: EngineInterfaceTests.aRequestWithoutAnArgumentForEachParameterNeverReachesTheEngine -->
- A solution or an antiderivative is given with how the engine checked
  it, by simplifying or at points; a result of solve or integrate that says
  it was not checked is not given, and its line says "The answer could not
  be confirmed, so it is not shown."
  <!-- test: WorksheetTests.aSolutionOrAnAntiderivativeTheEngineDidNotCheckIsNotGiven -->
  <!-- test: WorksheetTests.aResultCheckedSymbolicallyOrNumericallyIsGivenWithHowItWasChecked -->
  <!-- test: WorksheetTests.aLineSolvedWithAnUncheckedRootSaysTheAnswerCouldNotBeConfirmed -->
- A request and a reply cross to the engine in one encoded form, with its
  version, which `EngineCoding.swift` documents: each structure in it as
  the structure's own encoded form writes it, in one spelling, read back
  the same; another spelling or version, a structure past its bounds, and
  a request without an argument for each parameter, is refused by name. A
  failure carries only a key of the table of sentences, and a key the
  table does not have is read as the general sentence.
  <!-- test: EngineInterfaceTests.aRequestIsWrittenInItsOneSpellingAndReadsBack -->
  <!-- test: EngineInterfaceTests.aReplyIsWrittenInItsOneSpellingAndReadsBack -->
  <!-- test: EngineInterfaceTests.aRequestInAnyOtherSpellingIsRefusedByName -->
  <!-- test: EngineInterfaceTests.aStructurePastItsBoundsIsNeitherWrittenNorRead -->
  <!-- test: EngineInterfaceTests.aRequestWithoutAnArgumentForEachParameterIsNeitherWrittenNorRead -->
  <!-- test: EngineInterfaceTests.aFailureCarriesOnlyAKeyAndAKeyTheTableDoesNotHaveIsReadAsTheGeneralSentence -->
- `fixtures/expressions.json` holds a case of every kind of structure,
  every worked example of the operation table as a request and its reply,
  requests for a result's other forms with their replies, and every key of
  the table of sentences as a failure, in that form. It is what `make fixtures` writes from the Swift
  definitions, and every case in it decodes and encodes again unchanged.
  <!-- gate: scripts/check_fixtures_are_current.sh -->
  <!-- test: EngineInterfaceTests.everyKindOfStructureHasACase -->
  <!-- test: EngineInterfaceTests.everyStructureDecodesAndEncodesAgainUnchanged -->
  <!-- test: EngineInterfaceTests.everyRequestAndReplyDecodesAndEncodesAgainUnchanged -->
  <!-- test: EngineInterfaceTests.everyRequestForOtherFormsAndItsReplyDecodesAndEncodesAgainUnchanged -->
  <!-- test: EngineInterfaceTests.everyKeyOfTheTableOfSentencesIsAReplyThatDecodesAndEncodesAgainUnchanged -->
- An answer is one case or several, each with where it holds and what is so there:
  solutions, or that there is none, no real one, that every number is one, or that there
  is no value. It says whether some cases are left out. Solve is asked for one name,
  several, or a matrix of so many rows and columns, and an answer gives each unknown it
  was asked for and no other, with any number it leaves free by its count. Of the ways to
  say one thing that are told apart by how they are written, one is taken: no solution is
  in a list twice, nor a place in two cases, and what is to hold is in one order, each
  once, with a number alone on the right of a relation, two bounds of one thing as a chain,
  and no end at infinity. That 2a > 0 is a > 0, or b < a is a > b, is not told.
  `fixtures/expressions.json` holds an answer of each kind, which the app and the bridge
  each read and write again the same, and replies each one change from one of those, which
  neither takes: the line then says that the engine could not do this.
  <!-- test: EngineInterfaceTests.everyAnswerWrittenByHandReadsAndIsWrittenAgainAndNoOtherIsTaken -->
  <!-- test: EngineInterfaceTests.whereAResultHoldsDecodesAndEncodesAgainUnchangedAndWhatIsNoConditionIsRefused -->
  <!-- test: EngineInterfaceTests.whatIsAskedForIsNamesEachOnceOrAMatrix -->
  <!-- test: EngineHostTests.aReplyThatDoesNotAnswerWhatWasAskedIsTheGeneralSentenceAndOneThatDoesIsGivenWhole -->
- The engine solves linear equations together for several unknowns, by elimination, in
  exact numbers: any shape, with surds, π, e, logarithms and letters among the coefficients.
  How many solutions there are is told by the rank. `x + y = 3, x − y = 1` is `x = 2, y = 1`,
  `x + y = 3, x + y = 4` has no solution, and `x + y + z = 6, x − y = 2` leaves one number
  free. Where a letter decides, each case is worked out: `x + y = 1, 2x + 2y = k`
  has no solution where k ≠ 2, and where k = 2 has `x = 1 − t, y = t` for any t. A
  case is given for where an equation has no value, as `x/a = 1` where a = 0. What an integral,
  a sum, a product or a limit runs over is no letter: `x = ∫₁² 1/a da, y = a` is
  `x = ln 2, y = a`. Where one of those has a letter in it that it does not run over, its value is used
  as it is for one equation, no case is given for a number of that letter, and the answer says that others
  are not given: at such a number it may be another, as the limit of (a²t + 1)/(at + 1) as t goes to
  ∞ is a, and is 1 where a is 0. Where it holds on one side of a number alone, as the
  integral of 1/(t + a) from 1 to 2, the whole is not solved. 0 to the power of 0 is 1. Where a case
  cannot be worked out, as where sin a = 0, or there are more than an answer may
  hold, it says that others are not given. A number that cannot be told from 0 refuses the
  whole. Equations with too many kinds of number for their size, or an answer
  too long to read, are too large.
  <!-- test: SymPyEngineTests.oneSolutionNoneAndNoEndOfThemComeBackEachAsItsCases -->
- The engine solves polynomial equations together for up to four unknowns, and quotients of
  polynomials, where each coefficient comes to a fraction. `x² + y² = 5, xy = 2` has the four
  solutions `x = −2, y = −1`, `x = −1, y = −2`, `x = 1, y = 2` and `x = 2, y = 1`. How many
  different solutions there are, those that are not real among them, is worked out first, in whole
  numbers, and the answer has that many. Each is the root of one polynomial, and is shown in
  fractions to solve the equations; an answer that is not is not shown. The real ones are first,
  by the first unknown and then by the next. They are exact where each has a short form, and
  otherwise are decimals of 30 digits, or of more where fewer do not tell two apart, but for
  fractions: those of `(x² − 2)((x − 10⁻⁴⁰)² − 2) = 0, y = x` have 60. Where something typed
  divides by 0 is no solution. No solution is said where that is proved. Equations with another
  letter in them, a coefficient that is no fraction or an unknown in a function it says it cannot
  solve, and names nothing to try. More than 25 solutions for two unknowns, or 18 for three or
  four, or numbers too long, are too large.
  <!-- test: EngineInterfaceTests.ofASystemNotSolvedNothingIsNamedToTry -->
  <!-- test: SymPyEngineTests.polynomialsInSeveralUnknownsComeBackWithEverySolutionOrASentence -->
- Where such equations have no end of solutions, those that are not real among them, they are given
  as families: some unknowns are any number and each other is a quotient of polynomials in those,
  held to what it divides by not being 0. `X² = I` for a 2 by 2 matrix, asked by its entries, is I,
  −I and three families, and `X³ = I`, `X² = 0`, `X² = X` and `A·X = X·A` are given too. Each family
  is shown in fractions to solve the equations, and one that lies in others is left out. The real
  solutions come first, also where a family with i in it holds them: `x² + y² = 0` is x = y = 0, and
  then x = −i·t, y = t and x = i·t, y = t. A factor may have the root of one number in it, of up to
  64 binary digits, and no more than 24 families are given. What does not come apart into factors
  and equations of the first degree in an unknown is not listed, nor any part of it, and a sentence says that there is no end of solutions,
  complex ones included, and that they could not be listed. Most often that is one curve that does
  not factor, as `x² + y² = 4` typed twice is.
  <!-- test: SymPyEngineTests.equationsWithNoEndOfSolutionsGiveFamiliesOfThem -->
- Two equations of degree 5 in two unknowns, with 25 solutions, are stopped by a cancel, and the
  engine takes the next request, in less than a second of the processor's time.
  <!-- test: SymPyEngineTests.twoEquationsOfDegreeFiveAreStoppedByACancelWithinASecond -->
- An unknown matrix X of a size that is asked for is solved for by the same elimination, as its entries. The sides are
  multiplied out in the order typed, and each entry is one equation, so A·X = B, X·A = B, A·X·C + D = B and
  A·X = X·A are one method, for matrices that need not be square, and the answer is a matrix. Where A has no
  inverse there is no solution, or one with free numbers in it, counted along the rows. Where every matrix is a
  solution, each entry is a free number, and no answer for a matrix says that every number is one. A letter that is
  asked for as a number is solved for as one, so K·[1; 2] = [3; 6] has K = 3. A whole power of a matrix
  without X is worked out, and where an inverse in it has none for some value of a letter, that case has no
  value. The number 0 beside a matrix is nothing, so A·X = 0 may be typed, and any other number beside one says
  that the sizes do not fit. X⁻¹ or X in a function says that it cannot be solved, and so does X·X, but where it cancels in a
  matrix of no more than 5 by 5, as in (X + I)² − X². A power of a matrix past 400 it cannot solve either.
  <!-- test: SymPyEngineTests.anUnknownMatrixComesBackAsAMatrixInEachCase -->
- Ten equations in ten unknowns that take seconds are stopped by a cancel, and the engine takes the
  next request, in less than a second of the processor's time.
  <!-- test: SymPyEngineTests.tenEquationsInTenUnknownsAreStoppedByACancelWithinASecond -->
- The answer to an equation of numbers for one name is of one case, shown as it is said in the claims below, and one to
  an equation with another letter in it is of every case of the letters, or says that others are not given, as the claims
  on solve say. The cases of one linear equation are those it has with another beside it, but where solve and the
  elimination differ in what they ask: with `w = 1` beside it `x = ∫₀¹ t/c dt` says that others are not given, and alone
  that it has no value where c = 0. An answer of more cases, of more unknowns, with a number left free or with a
  stretch of values is drawn by its cases, as the claims on lines say. Where a part of one
  cannot be written as maths, or there are not so many letters as numbers in it, no part
  of it is shown and its line says "The answer cannot be written here."
  <!-- test: EngineInterfaceTests.aFamilySaysItsWholeNumberInItsFormAndIsReadAsItAlwaysWas -->
  <!-- test: EngineInterfaceTests.anAnswerOfSeveralCasesOrWithNumbersOfItsOwnHasNoFormsToShow -->
  <!-- test: WorksheetTests.anAnswerIsShownWholeOrTheLineSaysItCannotBe -->
  <!-- test: WorksheetTests.theLettersForItsNumbersAreInUseNowhere -->

- The engine runs over an interpreter that holds the bridge, each request
  and reply crossing in the encoded form. It loads once, when it is told to
  or at the first request, as a signpost interval named `Engine ready`, and
  its state is seen at each change. It sends one call at a time, whoever
  asks: a request made while it loads, or while another's call runs, waits,
  and one cancelled before it is sent sends nothing. With a scripted
  interpreter standing in for CPython, it keeps the same contract as the
  scripted engine.
  <!-- test: EngineHostTests.everyExampleGivesItsResult -->
  <!-- test: EngineHostTests.itLoadsOnceAndItsStateIsSeenAtEachChange -->
  <!-- test: EngineHostTests.aRequestCancelledWhileTheEngineLoadsSendsNothing -->
  <!-- test: EngineHostTests.aRequestCancelledBeforeItIsSentSendsNothing -->
  <!-- test: EngineHostTests.itSendsOneCallAtATimeWhoeverCallsIt -->
- A request cancelled or superseded while its call runs is interrupted,
  again on each tick of the engine's clock for as long as the call runs,
  less often once a limit has passed, and the interpreter is settled and its
  state put back before the next request is sent. A reply that comes after
  the cancel is not given. From the limit until that call ends, requests
  waiting and new ones fail at once with "Another line is still being
  stopped. Try again shortly."
  <!-- test: EngineHostTests.aCancelledCallIsInterruptedThenSettledAndRestoredAndTheNextIsUntouched -->
  <!-- test: EngineHostTests.anInterruptIsSentAgainOnEachTickUntilOneLands -->
  <!-- test: EngineHostTests.aCallThatNeverStopsIsInterruptedUntilItEndsAndTheEngineIsBusyMeanwhile -->
  <!-- test: EngineHostTests.aSupersededCallIsInterruptedAndRestoredBeforeTheNewerIsSent -->
- After the deliberately endless request is cancelled, every worked
  example still gives its result; a request superseded before it starts is
  never sent; a cancel's first interrupt goes out at once, and each after it
  one tick of the engine's clock later.
  <!-- test: EngineHostTests.afterTheEndlessRequestIsCancelledEveryExampleStillGivesItsResult -->
  <!-- test: EngineHostTests.aRequestSupersededBeforeItStartsIsNeverSent -->
  <!-- test: EngineHostTests.theFirstInterruptGoesOutAtOnceAndEachAfterItOneTickLater -->
- What the interpreter gives that is not a reply in the encoded form, a
  call that fails, and a failure the bridge names by a key the table does
  not have, are said as "This could not be worked out."; an engine whose
  state cannot be put back says so for every request after.
  <!-- test: EngineHostTests.aFailureTheBridgeNamesIsItsSentenceAndAnyOtherReplyIsTheGeneralOne -->
  <!-- test: EngineHostTests.aCallThatFailsOrIsInterruptedWithNoCancelIsRestoredAndSaidAsTheGeneralSentence -->
  <!-- test: EngineHostTests.anEngineWhoseStateCannotBeRestoredSaysSoForEveryRequestAfter -->
  <!-- test: EngineHostTests.aRequestWaitingWhenTheStateCannotBeRestoredIsNotSent -->
- A request has one reply, whichever launch of the app answers it. SymPy
  asks the facts that settle a question in one order, by name with the
  four that cost most last, where it drew a new order in each process,
  and the points it tries are drawn from a generator started the same for
  each request. `√(x²)` with `atanh(1.0000000001)` for x is that number,
  where one launch gave it, another left the root as it was and a third
  gave minus the number. Whether a whole number of 10,000 digits is below
  0 costs no test for primes, where it took 68 s in the launches that
  asked that first, and simplify of `log(2^3000000)` takes 0.1 s, where
  it took 14 s in a third of them.
  <!-- test: SymPyEngineTests.aReplyThatTurnedOnTheOrderSymPyDrewIsTheSameInEveryProcess -->
- The engine's Python, `bridge/`, builds a request's tree into SymPy's
  objects node by node, and reads no string as an expression or as code. One
  file of it, which samples curves, may import Python's `math`, and no other.
  <!-- gate: scripts/check_bridge.sh -->
- The engine gives the heights of an expression at up to 2,000 points a
  request, as doubles, with each other name in it given a number. A point has
  no height where any part of the expression has no real value, as (√x)² at
  −4 and 1/x at 0, or where the height is too large for a double. ∛(−8) is −2,
  `log` is to base 10, and angles may be in degrees. Each function it samples
  is held to SymPy's value at 12 points. A sum, a product, a limit, an
  integral, a derivative, a matrix, an equation, `besselj`, `erfi` or a
  function it does not know is said to be one it cannot draw. A power whose
  exponent has a decimal value in place of a name, as x^a with a = 0.2, has no
  height for a negative x. A part too large for a double can leave a gap where
  the whole is not, as √(cosh x) at 1000, and a point within rounding of the
  edge of a domain may have a height, as asin(sec x) near 0.
  <!-- test: SymPyEngineTests.theHeightsAreTheRealValuesAndAPointWithNoneHasNone -->
  <!-- test: SymPyEngineTests.everyDoubleCrossesAndComesBackTheSame -->
  <!-- test: SymPyEngineTests.whatCannotBeSampledSaysSoAndTheEngineTakesTheNext -->
- Heights are asked for and given in types of their own, and neither reply is
  read as the other, so none is taken for a result.
  <!-- test: EngineInterfaceTests.neitherReplyIsReadAsTheOther -->
  <!-- test: EngineInterfaceTests.aReplyIsOneHeightOrNoneForEachPointOrASentence -->
  <!-- test: EngineHostTests.aFailureIsItsSentenceAndAnyOtherReplyTheGeneralOne -->
- The engine gives the points marked on a curve, where it is 0 and where it
  turns, in up to 64 places a request, each a span of the variable. It gives
  one only where it proves there is one. At each it names, the curve crosses 0
  or its slope changes sign, in a span the whole of which the expression as
  typed has a value in; or, at a rational number, the value is worked out
  exactly to be 0. So a pole, a jump and a hole are none, x³ has no turning
  point at 0, and |x| and x^(2/3) have one there. A constant, and a stretch
  along which a curve is level or 0, however narrow, have none marked, and no
  point is given twice in a request's places. The bounds this rests
  on are held to values of 80 digits, of expressions and spans drawn at random
  from a fixed seed.
  <!-- test: SymPyEngineTests.aPoleAJumpAHoleAndAFlatStretchHaveNoneAndACornerIsATurningPoint -->
- A marked point's coordinates are results. Each is exact when it is a
  rational number of no large denominator, and otherwise a decimal of 30
  digits marked approximate, as √2 is for x² − 2 until its exact form is asked
  for. A height that is not known to so many digits is left out, as that of
  (x² − 2)² at √2 is: it is there a minimum and is not said to be a root. Nor
  is one given that is 10^1000 or more, or as small as 1 over that.
  <!-- test: SymPyEngineTests.aRootIsADecimalOfThirtyDigitsAndATurningPointAtAWholeNumberIsExact -->
  <!-- test: EngineInterfaceTests.aReplyIsThePointsAndHowManyPlacesWereLookedInOrASentence -->
- A request for exact forms gives those points again, of one kind, each with
  the exact form solve has for it, and its decimal after it: ±√2 for the roots
  of x² − 2, and π/2 for a maximum of sin x. Nothing solve gives is taken on
  its word. An exact form must lie as near the point's decimal as the point
  itself may, where there is only one point, and what is 0 at the point must
  come to exactly 0 there. Numbers that are not the point, one 10⁻⁴⁰ away
  among them, are put in solve's place in the tests and none is taken. The
  height is then exact too, and (x² − 2)² has a root at √2, as its height there
  is shown to be 0. A point solve has no such form for stays a decimal, as the
  root of cos x − x does.
  <!-- test: SymPyEngineTests.theRootsOfAParabolaAreDecimalsAndThenSquareRootsExactly -->
  <!-- test: SymPyEngineTests.aTurningPointWhoseHeightIsShownToBeZeroIsARoot -->
- A request may name a second curve over the same variable. It gives where the
  two meet, at the height of both, as they are proved and then in their exact
  forms, and which of its places the two are the same all along, wherever both
  have a value: at once where they are written alike once each absolute value
  is what is under it or its negative, as x and |x| are for x not negative, and
  with the exact forms where SymPy simplifies their difference to 0, as it does
  (x + 1)² − x² − 2x − 1, and the two agree to 40 digits at eight numbers. That
  is said only where what is under each odd root is shown to be of one sign all
  over the place, as SymPy's root of a negative number is another than the
  app's. No point is marked where they are the same, and curves that only come
  close are not said to be.
  <!-- test: SymPyEngineTests.aParabolaAndALineMeetAtADecimalAndThenAtASquareRoot -->
  <!-- test: SymPyEngineTests.curvesThatAreTheSameAlongAStretchAreSaidToBeAndHaveNoPointThere -->
- A request for points stops after a set amount of work and says how many of
  its places it looked in; the rest are for another request. One stopped by a
  cancel leaves an engine that gives the same points. Points cannot be marked
  on what cannot be drawn, nor on a curve with gamma, erf or a factorial of
  the variable in it, or one too long, and the engine says so. One is too long
  when its numbers, names, sums, products and fixed powers count 1 each, a
  function 4, and a cotangent, secant or cosecant 8, with 1 more for each
  1,000 bits of a number, and come to more than 150. A value is worked out
  exactly only while its numbers are not too long, as those of (x^999)^999 are:
  a point that needs more is a decimal, or left out.
  <!-- test: SymPyEngineTests.aRequestStoppedPartwayLeavesAnEngineThatGivesTheSamePoints -->
  <!-- test: SymPyEngineTests.aCurveWithNoBoundsSaysItCannotBeMarkedAndTheEngineTakesTheNext -->
  <!-- test: SymPyEngineTests.numbersTooLongAreNotWorkedOut -->
  <!-- test: EngineHostTests.aFailureIsItsSentenceAndAReplyThatLookedInNoPlaceOrInTooManyIsTheGeneralOne -->
- A request of any kind whose decimals have more than 99,999 places between
  them is refused as too large for the engine.
  <!-- test: SymPyEngineTests.numbersTooLongAreNotWorkedOut -->
- A request for heights waits while any for a result does, and is not
  stopped by one: a line goes ahead of a curve, and the curve is finished
  after it. Lines that ask without a pause hold a curve back for as long as
  they do. A call for heights the engine has already begun is left to end,
  and the engine refuses one that is too much work. One cancelled before
  then is not given to the engine, but for one cancelled just as its turn
  comes, which may be.
  <!-- test: EngineInterfaceTests.aLineGoesAheadOfACurveThatWaitedLonger -->
  <!-- test: EngineInterfaceTests.heightsTheEngineHasAreLeftToEndAndALineIsNext -->
  <!-- test: EngineInterfaceTests.aCancelledSamplingThrowsCancelledAndTheEngineTakesTheNext -->
  <!-- test: EngineInterfaceTests.heightsCancelledWhileTheyWaitNeverReachTheEngine -->
  <!-- test: EngineHostTests.heightsCancelledWhileTheEngineLoadsAreNeverSent -->
  <!-- test: PlottingTests.aCurveIsWholeThoughLinesAskForResultsAllTheWhile -->
  <!-- test: SymPyEngineTests.aLineAskedForWhileACurveIsSampledHasItsResultAndTheCurveItsHeights -->
- A request for the points marked on a curve waits while any for a result, for
  the height a trace shows or for heights does, for as long as those are asked
  for, so a finger that keeps moving along a curve keeps it waiting. It is left
  to end as one for heights is. One that may take the engine long waits for
  every other, and gives way: a line, a line's other forms, the height a trace
  shows or a curve's heights stop it, or take it out of line if the engine has
  not begun on it. It is asked again once 250 ms have gone by with none of those
  in line or in the engine, counted from when the last of them ended. So a curve
  sampled in several calls, with less than that between them, stops it once at
  most, however long each call takes. It is given up, and says which, once the
  engine has begun on it and been stopped three times, or has taken longer than
  it was given in one try. That time starts when the engine,
  loaded, begins on it, and a stop before then is not one of the three. A cancel
  or a newer window of its curve ends it at once, while it waits as well. While
  lines or curves never leave the engine 250 ms it waits, for as long as that
  lasts. A request for exact forms is asked so, with ten seconds, which is a
  choice: no reading of the time these take set it.
  <!-- test: EngineInterfaceTests.aLineIsFirstThenHeightsThenPointsThenSlowPoints -->
  <!-- test: EngineInterfaceTests.pointsTheEngineHasAreLeftToEndAndALineIsNext -->
  <!-- test: EngineInterfaceTests.slowPointsAreStoppedForAnythingButPointsAndAskedAgain -->
  <!-- test: EngineInterfaceTests.aCurveSampledInThirteenCallsStopsSlowPointsOnce -->
  <!-- test: EngineInterfaceTests.aCurveSampledAroundALineStopsSlowPointsOnce -->
  <!-- test: EngineInterfaceTests.theTimeTheEngineLoadsIsNoPartOfTheLimit -->
  <!-- test: EngineInterfaceTests.aStopWhileTheEngineLoadsIsNoTry -->
  <!-- test: EngineInterfaceTests.aCancelOrANewWindowEndsThePauseAtOnce -->
  <!-- test: EngineInterfaceTests.theQueueDoesWhatItsDocsSay -->
  <!-- test: EngineInterfaceTests.slowPointsStoppedThreeTimesAreGivenUpAndNotAskedAgain -->
  <!-- test: EngineInterfaceTests.slowPointsThatTakeTooLongAreStoppedAndGivenUp -->
  <!-- test: SymPyEngineTests.exactFormsGivenUpLeaveAnEngineThatGivesTheSame -->
  <!-- test: EngineInterfaceTests.whateverTheOrderEachRequestEndsAndEveryLineHasItsResult -->
- The height a trace shows is asked for after every result and before a curve's
  heights, and one for a newer place takes the place of the last. It gives
  way as points that may take long do, but to a line and its other forms alone:
  once one has stopped it, it is asked again when 250 ms have gone by without
  one, and a curve's heights go before it until then. Heights that wait go
  before a second trace, so traces one after another hold no curve back for
  good. It stops points that may take long.
  <!-- test: EngineInterfaceTests.aTraceGoesAfterALineAndAheadOfACurve -->
  <!-- test: EngineInterfaceTests.aLineStopsATraceWhichIsAskedAgainAndACurveDoesNot -->
  <!-- test: EngineInterfaceTests.aTraceStopsSlowPointsAndNoHeightsOrForms -->
  <!-- test: EngineInterfaceTests.aTraceSupersedesTheLastOneOfItsCurveAndNothingElseOfIt -->
  <!-- test: EngineInterfaceTests.tracesOneAfterAnotherKeepNeitherHeightsNorALineWaiting -->
  <!-- test: EngineInterfaceTests.theQueueDoesWhatItsDocsSay -->
- That height is the engine's own approximation of the exact expression at an
  exact number, and never a double the curve is drawn from: sin(x⁵⁰) at 3.127 is
  0.674, where its double is 0.985. The doubles say only whether the curve has a
  value there. Its digits are counted, and are as right as Approximate's: a
  height the engine gives fewer digits of than are shown is said not to be
  known, as is one that would take a number of too many digits. One whose
  digits cannot be counted beforehand, as that of x^(10!) at 1.001, is asked
  for, and the engine works it out in decimals alone: ≈ 1.514805773×10^1575.
  <!-- test: SymPyEngineTests.theDigitsAreTheValuesWhereTheDoublesAreNot -->
  <!-- test: SymPyEngineTests.whereTheCurveHasNoPointThereIsNoValue -->
  <!-- test: SymPyEngineTests.aHeightTheEngineCannotGiveIsNotKnown -->
  <!-- test: SymPyEngineTests.aPowerThatIsNotCountedIsWorkedOutInDecimalsAlone -->
  <!-- test: EngineInterfaceTests.aPowerOfTooManyDigitsIsNeverAskedFor -->
- A curve's points are marked in windows of their own, which supersede no
  sampling of it: a newer window to draw it supersedes both.
  <!-- test: EngineInterfaceTests.markingACurveSupersedesNoSamplingOfIt -->
  <!-- test: EngineInterfaceTests.markingACurveLeavesHeightsThatWaitWhole -->
  <!-- test: EngineInterfaceTests.aNewerWindowOfTheCurveSupersedesItsPoints -->
- A curve's windows have an order. Once a newer one has asked for heights,
  the older is superseded, whether or not it was cancelled, and its next call
  never displaces the newer's. A curve and a line never supersede each other,
  though their owners be equal.
  <!-- test: EngineInterfaceTests.anOlderWindowsCallNeverDisplacesANewersThatTheEngineHasOrThatWaits -->
  <!-- test: EngineInterfaceTests.aNewerWindowSupersedesAnOlderOneThatWaitsAndOneTheEngineHas -->
  <!-- test: EngineInterfaceTests.aWindowThatHasNotAskedSupersedesNothing -->
  <!-- test: EngineInterfaceTests.aCallFromACancelledTaskSupersedesNothing -->
  <!-- test: EngineInterfaceTests.aCurveAndALineOfOneOwnerDoNotSupersedeEachOther -->
  <!-- test: PlottingTests.anOlderWindowsNextCallLeavesTheNewersCurveWhole -->

## Worksheet

- A worksheet is sections in order, each with a title of one line and an
  ordered list of lines. A line holds its expression as typed, what it
  shows as its result or in place of one, and, if an operation made it,
  the operation, its arguments and the line it came from. Lines and
  sections are given identities by counting, and none is given twice.
  <!-- test: WorksheetTests.aLineHoldsItsExpressionAndTheNumberTheNativeArithmeticWorksItOutTo -->
  <!-- test: WorksheetTests.aLineAnOperationMadeHoldsTheOperationAndTheLineItCameFromAndAsksTheEngine -->
  <!-- test: WorksheetTests.linesAreGivenIdentitiesByCountingAndNoneIsGivenTwice -->
  <!-- test: WorksheetTests.aSectionIsRetitledWithOneLineOfTextAtMostAHundredScalarsLong -->
- A line can hold a point of the graph, as the pair `(√2, 0)`, straight below
  its curve's line, with "From the graph" above it. A coordinate is exact, or
  is rounded to ten digits and has ≈ before it, which VoiceOver reads as
  "approximately". It has it for as long as it is the number the graph gave: a
  key that is taken back leaves it, and a change to the other coordinate says
  nothing of it. It is offered no badge, as the line a badge makes would show its
  digits as exact. In `p := (≈ 0.7390851332, 0)` it is marked too, in the
  Variables panel as well, and a line that uses `p` is refused.
  <!-- test: WorksheetTests.aPointIsAPairStraightBelowItsCurvesLine -->
  <!-- test: WorksheetTests.aRoundedCoordinateIsHeldToTheDigitsAnAnswerIsShownWithAndSaidToBeRounded -->
  <!-- test: WorksheetTests.aRoundedCoordinateOffersNoBadgeAndAnExactOneBesideItDoes -->
  <!-- test: WorksheetTests.aRoundedCoordinateIsMarkedWhileItIsTheNumberTheGraphGave -->
  <!-- test: WorksheetTests.aNameDefinedAsAPointWithARoundedCoordinateShowsSoAndCannotBeUsed -->
  <!-- test: WorksheetTests.aFunctionDefinedAsAPointWithARoundedCoordinateCannotBeCalled -->
  <!-- test: WorksheetTests.aPointIsOneStepToUndoAndSoIsEmptyingItsLine -->
  <!-- test: MathLayoutTests.aRoundedNumberHasItsMarkInItsFirstNodesBox -->
- Every change, to insert, edit, move or remove a line, or to insert,
  retitle or remove a section, is a function from one worksheet value to
  the next, or is refused by name and leaves it as it was. A removed
  section's lines join the section before it. A worksheet holds at most
  1,000 lines and 100 sections, and a title at most 100 Unicode scalars,
  with no control or format character but the zero-width joiner and
  non-joiner.
  <!-- test: WorksheetTests.aChangeLeavesTheWorksheetItWasAppliedToAsItWas -->
  <!-- test: WorksheetTests.aLineMovesWithinItsSectionAndToAnother -->
  <!-- test: WorksheetTests.aRemovedSectionsLinesJoinTheSectionBeforeOrTheOneAfterIfItWasFirst -->
  <!-- test: WorksheetTests.aChangeToWhatIsNotThereIsRefused -->
  <!-- test: WorksheetTests.aWorksheetHoldsAtMostAThousandLinesAndAHundredSections -->
- After every change each line is read again from its expression, and
  nothing is worked out in the change itself, so no change costs more
  than reading the worksheet. A line typed waits, with no value shown,
  until the recalculation works it out, by the native arithmetic where it
  is of its shape and otherwise by the engine, asked to simplify it; an
  equation, an inequality, a chain, a system, a list, a tuple, a matrix, or one name, or i or ∞, asks
  nothing and is shown as typed. π and e alone are asked about, as each has a
  decimal to show. A line an operation made waits for the
  engine, asked for that operation. A line that does not read, a division by zero and a number
  too large each say so in a sentence.
  <!-- test: WorksheetTests.anOperationLineIsNotWorkedOutNativelyAndATypedLineIsOnlyWhenItCanBe -->
  <!-- test: WorksheetTests.anEditWorksTheLineOutAgainAndShowsNoEarlierResult -->
  <!-- test: WorksheetTests.eachRefusalOfTheNativeArithmeticIsSaidInASentence -->
  <!-- test: WorksheetTests.anAngleInDegreesGoesToTheEngineAsItWasRead -->
  <!-- test: WorksheetTests.anEquationAListATupleAMatrixOrALoneNameOrConstantAsksNothingAndIsShownAsTyped -->
  <!-- test: WorksheetTests.piAndEAskForTheirDecimalsAndIAndInfinityAreShownAsTyped -->
  <!-- test: WorksheetTests.everyOperationAsAnOriginAsksTheEngineForThatOperationInOrder -->
- An inequality, typed with `<`, `>`, `≤` or `≥`, is one sign in a line with
  something on each side of it, or two that point the same way (a chain). A line
  with any other two relations, and
  a sign inside a template, brackets or a pair, are refused with a sentence.
  Names in one are shown as they are typed. No operation takes one: the whole
  of one selected is offered Plot alone, where it has one sign and x or y, and else the
  bubble beside the line says "An inequality is kept as it is typed."; a line an
  operation made that is edited to say one says "This cannot be done to an inequality." and asks the engine nothing; and
  the bridge refuses one it is sent. A system with an inequality in it is the same, and the
  bubble says "A brace with an inequality is not solved."; a line that is solved, edited
  to hold one, says "This cannot be done to an inequality.", and one any other operation
  made, edited to a system, "This cannot be done to a system.". Neither has a curve. A row
  of one never defines a name, though it starts `f(x) =`.
  <!-- test: WorksheetTests.anInequalityIsShownAsTypedAndAsksNothing -->
  <!-- test: WorksheetTests.aChainAndASystemAreShownAsTypedAndAskNothing -->
  <!-- test: WorksheetTests.aSystemWithABlankRowSaysThatABoxIsEmptyAndAsksNothing -->
  <!-- test: WorksheetTests.aRowThatStartsAsAFunctionDoesDefinesNothing -->
  <!-- test: WorksheetTests.everyOperationRefusesAnInequalityAChainAndASystemWithOneAndAsksNothing -->
  <!-- test: OperationsTests.aChainAndASystemWithOneAreOfferedNothingAndASentenceSaysSo -->
  <!-- test: AppUITests.aChainAndASystemWithOneHaveNoBadgeAndSayWhy -->
  <!-- test: OperationsTests.anInequalityIsOfferedNothingAndASentenceSaysSo -->
  <!-- test: AppUITests.anInequalitySelectedWholeIsOfferedPlotAloneOrSaysThatNoOperationTakesOne -->
  <!-- test: OperationsTests.whatIsNotAHeightOverOneNameSaysWhy -->
- A line that does not read says what is wrong, with a sentence for every
  refusal the reading gives that names the sign, the name or the number it is
  about, as "Something is missing after +.", "Put × before 2, or make it a
  power." or "f takes one value in its brackets.", and marks the part the
  refusal is about with a dashed underline: `(×)² − 1`, a times typed for
  an x, marks its `×`.
  <!-- test: ExpressionCoreTests.everyRefusalSaysWhatIsWrongAndWhere -->
  <!-- test: ExpressionCoreTests.aSignWithNothingBesideItSaysWhichSide -->
  <!-- test: ExpressionCoreTests.aTimesInBracketsSquaredLessOneIsRefusedAtTheTimes -->
  <!-- test: WorksheetTests.eachRefusalOfTheNativeArithmeticIsSaidInASentence -->
  <!-- test: AppUITests.aTimesTypedForAnXSaysWhatIsWrongAndIsMarked -->
- Every sentence beside or beneath a line is in one table (`Said`), in the
  words of the maths, with none that names a part of the app but for a line that
  could not be worked out as the engine did not load. Where this page says that
  the engine cannot solve an equation, its line says "No way to solve this was
  found.", and where it says that the engine could not do something, "This could
  not be worked out."; neither says that there is no answer. A saved worksheet
  holds the key of a sentence and not its words, so one saved before a sentence
  was reworded opens and says the new one.
  <!-- test: ExpressionCoreTests.theSentencesOfALineAreInOnePlace -->
  <!-- test: ExpressionCoreTests.eachSentenceIsShortAndNamesNoPartOfTheApp -->
  <!-- test: WorksheetTests.aSentenceIsSavedByItsKeyAndOpensInTheWordsOfToday -->
- Where something can be done next the line says so after why it has no answer.
  Of numbers with a limit, a sum, a product or an integral between two ends in
  them it says "No exact value was found. Try it as a decimal."; of the same with
  letters, that it may have a decimal with numbers for them, and of an indefinite
  integral, between two numbers. An equation of one name says that plotting each
  side may show where they meet, one with other names that numbers in their place
  may help, and a limit from both sides that does not exist that one from the left
  or the right may. A decimal so tried may not be found either, and that of an endless
  sum can run until it is cancelled, as of 1/(k³ + √k).
  <!-- test: EngineInterfaceTests.aDecimalIsNamedOnlyWhereOneIsWorkedOut -->
  <!-- test: EngineInterfaceTests.anEquationNotSolvedIsNotSaidToHaveNoSolution -->
  <!-- test: EngineInterfaceTests.aLimitFromBothSidesSaysThatOneSideMayHaveOne -->
  <!-- test: EngineInterfaceTests.whatAnOperationIsNotGivenIsWhatItTakes -->
- A line typed as `name := expression` gives the name the line's value
  for the lines below it in its section; a use above it, and a name no line
  defines, is left as a name, and a new section starts with no names. A
  line that uses a name whose definition above does not read, as `a := 3 +`
  part way through being typed, is refused and says so, and is worked out
  once the definition reads. A
  second definition of a name in a section is an error on its own line,
  and the first stands; once the first is removed, the second stands.
  <!-- test: WorksheetTests.aDefinitionGivesItsNameAValueForTheLinesBelowIt -->
  <!-- test: WorksheetTests.aUseAboveTheDefinitionAndANameWithNoDefinitionAreLeftSymbolic -->
  <!-- test: WorksheetTests.aSecondDefinitionInASectionIsAnErrorOnItsLineAndTheFirstStands -->
  <!-- test: WorksheetTests.onceTheFirstDefinitionIsRemovedTheSecondStands -->
  <!-- test: WorksheetTests.aNewSectionStartsWithNoNames -->
  <!-- test: WorksheetTests.aChangeToADefinitionReachesEveryLineThatUsesItThroughOthers -->
  <!-- test: WorksheetTests.aDefinitionMovedAboveItsUseGivesItAValueAndMovedBackLeavesItAName -->
  <!-- test: WorksheetTests.aDefinitionPartWayThroughBeingTypedDefinesNothing -->
  <!-- test: WorksheetTests.aUseBelowADefinitionPartWayTypedIsRefusedUntilItReads -->
  <!-- test: WorksheetTests.aNameOfATemplateOrAFunctionIsItsOwnBelowADefinitionThatDoesNotRead -->
- A line that uses a name whose definition has no value yet waits, with no
  value shown; one whose definition failed says which name, and shows no
  value. A definition in terms of itself, directly or through others, is
  refused.
  <!-- test: WorksheetTests.aLineThatUsesADefinitionWithNoValueYetWaitsForIt -->
  <!-- test: WorksheetTests.aLineWhoseInputFailedSaysWhichAndShowsNoValue -->
  <!-- test: WorksheetTests.aDefinitionInTermsOfItselfIsRefusedAndTheLinesThatUseItSaySo -->
- A line typed as `f(x) = x²` defines a function for the lines below it in
  its section: there `f(2)` is 4 and `f(a + 1)` is `(a + 1)²`. It takes one
  or more parameters, and is what was typed with what the call gives in
  place of them, so after `f(x) = x/x`, `f(0)` divides by zero. A parameter
  is a name of its own definition alone: `x := 5` above changes nothing in
  `f(x) = x²`. Any other name in the definition has the value the lines
  above it give. The call is one operand: `f(2)²` is the square of `f(2)`
  and `2f(3)` twice `f(3)`.
  <!-- test: WorksheetTests.aDefinedFunctionIsCalledOnTheLinesBelow -->
  <!-- test: WorksheetTests.aBodyUsesTheDefinitionsAboveItAndItsParametersAreItsOwn -->
  <!-- test: WorksheetTests.aCallIsOneOperandWhateverStandsAroundIt -->
  <!-- test: AppUITests.aFunctionTypedIsCalledOnTheNextLine -->
- `f(x) = x²` typed with `=` defines f the first time a section says it, which
  is settled as the sign is typed, in the same step to undo, and the caret
  stays where it is. It does so where what stands left of the line's first sign
  is a name and one pair of brackets that holds only names, as `f(x)` or
  `f(x, y)`, and no other line of the section, above or below, defines that
  name; so `a(x) = 6` with nothing defined defines a. Anywhere else `=` is an
  equation, as in `f(2) = 4`, `2f(x) = 8`, `y = x²`, `a = 5` and
  `sin(x) = 1`, and in `f(x) = 4` below `f(x) = x²`. `:=` typed by its key
  stays the sign of a definition.
  <!-- test: WorksheetTests.eachShapeOfLeftSide -->
  <!-- test: WorksheetTests.anEquationOfAFunctionOfTwoNamesIsOneBelowItsDefinition -->
  <!-- test: WorksheetTests.aNameWithAValueIsNotDefinedAsAFunction -->
  <!-- test: WorksheetTests.theTemplateACallIsWrittenWithIsAHeadToo -->
  <!-- test: WorksheetTests.theLinesBelowCallAFunctionDefinedByEquals -->
  <!-- test: WorksheetTests.aLineBelowDefinesTheNameAsMuchAsOneAbove -->
  <!-- test: WorksheetTests.aNewSectionDefinesTheNameAfresh -->
  <!-- test: WorksheetTests.aLinePartWayTypedNeverHasAnotherMeaning -->
  <!-- test: WorksheetTests.theKeyForADefinitionIsLeftAsTyped -->
  <!-- test: WorksheetTests.aFunctionDefinedByEqualsIsTheLineTheOtherKeyTypes -->
  <!-- test: AppUITests.equalsAndWhatItMeansAreOneStepAndTheCaretStays -->
  <!-- test: AppUITests.aFunctionTypedWithEqualsIsCalledAndThenEquated -->
  <!-- test: AppUITests.theCaretStaysInsideTheBracketsAsTheSignTurns -->
  <!-- test: AppUITests.inPlaceOfANameTheSignIsAsTyped -->
  <!-- test: AppUITests.noKeyHasTheMarkOfADerivative -->
- After `f(x)` the sign is drawn `=` whichever it means, that of the key `:=`
  too, with every box and every place of the caret the same. The line says which it is in quiet words where an
  answer would be: "defines f", or "equation", as `f(x) = 4` does below
  `f(x) = x²`. `a := 5` is drawn as typed, and so is the `:=` of
  `f(2) := 4` and `sin(x) := x²`, which define nothing and say why. No other
  line has the words. A line that is refused says why in their place, and the
  line of an operation has its answer there; a line that waits for a name has
  them from the start. They are beside the line, or beneath one too long for
  that, and never over its maths, on a screen 375 points wide and at the largest
  text size; and no line is taller or shorter as the keypad edits it. VoiceOver
  reads a definition as "f of x is defined as x squared" and then the words, and
  says the words once a line is typed, as it says an answer. Solve is offered on
  a line that says "equation" and not on one that says "defines f". Undo takes
  the sign and its words away in one step. `make test-ui` finds the words where
  they are in a closed iPhone Duo at the usual text size and the largest.
  <!-- test: MathLayoutTests.afterAFunctionTheSignIsDrawnAsEquals -->
  <!-- test: MathLayoutTests.anywhereElseItIsDrawnAsItIs -->
  <!-- test: MathLayoutTests.aSecondSignIsDrawnAsItIs -->
  <!-- test: WorksheetTests.aDefinitionAndAnEquationSayWhichTheyAreAndNoOtherLineDoes -->
  <!-- test: WorksheetTests.aLineThatIsRefusedSaysWhyAndNotWhatItsSignMeans -->
  <!-- test: WorksheetTests.aDefinitionThatWaitsForANameSaysItIsOne -->
  <!-- test: WorksheetTests.aLineAnOperationMadeSaysNothingOfItsSign -->
  <!-- test: AppUITests.theWordsAreBesideALineOrBeneathItAndNotOverIt -->
  <!-- test: AppUITests.noLineChangesHeightAsItIsEdited -->
  <!-- test: AppUITests.solveIsOfferedWhereTheLineSaysItIsAnEquation -->
  <!-- test: AppUITests.undoTakesTheSignAndItsWordsAway -->
- What that sign means is settled as the sign, or what stands left of it, is
  edited, and is then kept: no change to another line turns an equation into a
  definition or a definition into an equation. With its definition deleted,
  `f(x) = 4` says that no line above defines f and that the `=` typed again
  defines it here, and with its definition moved below it, that f is defined on
  a line below. A second `f(x) := 7`, typed by the key `:=`, is refused, and as
  it is drawn as the equation is, the line says that the `=` typed again makes it
  one; a second `a := 5` says only that a is defined already. The sign of a definition is an equation's once the left side is
  edited to be no `f(x)`. A saved worksheet opens with every line as it was.
  Every row of the reading's fixture, and every line these tests type, reads
  after an edit as it is typed, but the few that define a function by `=`,
  which the test lists.
  <!-- test: WorksheetTests.onlyAnEditSettlesTheSign -->
  <!-- test: WorksheetTests.theSignIsSettledAsItOrWhatStandsLeftOfItIsEditedAndNotOtherwise -->
  <!-- test: WorksheetTests.noLineThatWasNotItselfEditedTurns -->
  <!-- test: WorksheetTests.withItsDefinitionGoneAnEquationIsRefusedAndUndoGivesItBack -->
  <!-- test: WorksheetTests.aSecondDefinitionDrawnAsAnEquationSaysHowToMakeItOne -->
  <!-- test: WorksheetTests.everySavedFixtureKeepsItsTrees -->
  <!-- test: WorksheetTests.aSavedWorksheetWithFunctionsMeansWhatItDid -->
  <!-- test: WorksheetTests.everyRowOfTheReadingFixtureReadsAsBeforeOnceEditedButADefinition -->
  <!-- test: WorksheetTests.everyLineTheTestsTypeReadsAsBeforeOnceTypedByEditsButADefinition -->
- A name defined as a value multiplies the brackets after it: after
  `a := 3`, `a(b + 1)` is `3(b + 1)`. A name with no definition above it
  before brackets, or before a power or a factorial drawn with brackets
  first, whatever the power holds, is refused, as either could be meant, and
  the sentence says to put `×` after it or define it above as a function. The app puts
  `×` there in what it writes itself, as `x × (x + 1)²`.
  A parameter in its own definition, and the variable of a sum, a product,
  an integral, a derivative or a limit in its body, is a value, so
  `f(x) = x(x + 1)` is `x × (x + 1)`. Where it is spelt as a function is,
  as the f of `g(f) = f(2)` after `f(x) = x²`, it is refused before
  brackets, and the sentence says to put `×` after it or use another name.
  <!-- test: WorksheetTests.aNameDefinedAsAValueMultipliesTheBracketsAfterIt -->
  <!-- test: WorksheetTests.aParameterOrATemplatesVariableMultipliesTheBracketsAfterIt -->
  <!-- test: WorksheetTests.aParameterOrATemplatesVariableSpeltAsAFunctionIsRefusedBeforeBrackets -->
  <!-- test: ExpressionCoreTests.aRowReadsAs -->
  <!-- test: ExpressionCoreTests.everyCaseReadsAsTheFixtureSays -->
  <!-- test: ExpressionCoreTests.aRowIsRefusedWhere -->
  <!-- test: ExpressionCoreTests.everyGeneratedStructureReadsBackAsItWasWritten -->
  <!-- test: ExpressionCoreTests.aPowerIsReadAsDrawnWithBracketsFirstWhereTheWriterTakesItSo -->
  <!-- test: WorksheetTests.deletingAFunctionNeverMakesARefusedLineAProduct -->
- A function with no brackets after it, one given more or fewer values than
  it has parameters, one defined in terms of itself, a parameter named
  twice, a name defined both as a function and as a value, and a definition
  of a function the engine has, as `sin(x) := x²`, each say so in a
  sentence. So does a call that would have a name captured by a template or
  a parameter, one that gives a value to a parameter its definition has a
  derivative or an indefinite integral by, and one of a function whose own
  definition is refused. Calls inside calls are read and worked out on a
  small stack as deep as a line may nest.
  <!-- test: WorksheetTests.aFunctionUsedOtherwiseThanItIsDefinedSaysSo -->
  <!-- test: WorksheetTests.aFunctionInTermsOfItselfIsRefused -->
  <!-- test: WorksheetTests.aNameIsAFunctionOrAValueAndTheFirstDefinitionStands -->
  <!-- test: WorksheetTests.aFunctionTheEngineHasKeepsItsMeaning -->
  <!-- test: WorksheetTests.aNameIsNeverCapturedByAParameterOrATemplatesVariable -->
  <!-- test: WorksheetTests.aParameterADerivativeOrAnIntegralIsOverIsGivenNoValue -->
  <!-- test: WorksheetTests.aCaptureSaysWhatHoldsTheNameAndWhatTakesIt -->
  <!-- test: WorksheetTests.aPowerOfAPowerOrOfAFactorialOfACallSaysWhereItsBracketsGo -->
  <!-- test: WorksheetTests.aCallOfAFunctionWhoseDefinitionIsRefusedPointsAtTheDefinition -->
  <!-- test: WorksheetTests.callsAsDeepAsATreeAreWorkedOutOnASmallStack -->
  <!-- test: ExpressionCoreTests.aTreeAtTheDepthBoundIsReadOnASmallStack -->
- A line that calls a function is worked out again when the definition
  changes, and is refused once it is deleted, or moved below the line or to
  another section. A call is selected as one part of its line, and a badge
  on it asks the engine about what the function gives.
  <!-- test: WorksheetTests.aCallIsWorkedOutAgainWhenTheDefinitionChanges -->
  <!-- test: WorksheetTests.aCallWhoseDefinitionIsDeletedOrMovedBelowOrInAnotherSectionSaysSo -->
  <!-- test: WorksheetTests.aBadgeOnACallAsksTheEngineForWhatTheFunctionGives -->
  <!-- test: WorksheetTests.aCallInAnIntegralAndInAnEquationAsksWhatTheRealEngineIsHeldTo -->
  <!-- test: SymPyEngineTests.aCallInsideAnIntegralAndInAnEquationIsWorkedOutByTheRealEngine -->
  <!-- test: AppUITests.theCallIsSelectedByWideningAndItsBadgeSendsWhatItGives -->
  <!-- test: WorksheetTests.aSavedWorksheetReadsItsCallsAgainWithTheirAnswers -->
- A saved line that holds a name with no definition before a power drawn
  with brackets first, `x(x + 1)²` or `x((x + 1)!)²`, which an earlier version read as a product, opens
  as it was typed and says why it is not read; the answer saved with it is
  let go.
  <!-- test: WorksheetTests.aSavedLineOnceReadAsAProductOpensAsTypedAndSaysWhyItIsRefused -->
  <!-- test: WorksheetTests.aSavedPowerThatDrawsBracketsFirstOpensAsTypedAndIsRefused -->
- A sum's, a product's, a limit's or a definite integral's own variable is
  not given a definition's value inside its body, and a value the template
  would capture is refused, as is a value that holds a name defined only
  below its own definition; a defined name is refused as the variable of a
  derivative, an indefinite integral or an operation, and a line that its
  names' values would take past the structure's bounds is refused.
  <!-- test: WorksheetTests.aTemplatesOwnVariableIsNotGivenTheValueButItsLimitsAre -->
  <!-- test: WorksheetTests.aValueATemplateWouldCaptureIsRefused -->
  <!-- test: WorksheetTests.aDefinedNameIsRefusedAsTheVariableOfADerivativeAnIntegralOrAnOperation -->
  <!-- test: WorksheetTests.aValueThatWouldTakeALinePastTheBoundsIsRefused -->
  <!-- test: WorksheetTests.aValueThatHoldsANameDefinedOnlyBelowItIsRefusedWhereItIsUsed -->
  <!-- test: WorksheetTests.anEnginesValueThatHoldsANameDefinedBelowIsRefusedWhereItIsUsed -->
  <!-- test: WorksheetTests.aValueIsCapturedThroughNestedTemplatesByAnyVariableAroundIt -->
- The lines that wait for the engine are asked in reading order, each
  line through the engine queue as its own owner, and a reply is taken in
  only while the line still waits for what it asked; the lines below are
  then worked out with its value, so a change is worked out down its
  dependants in order. A line changed while the engine works supersedes
  what it asked, a removed line's request is cancelled, and a reply to a
  request no line waits for is set aside; one that ends with no reply
  while its line waits is asked again. A line typed of the native
  arithmetic's shape is worked out by it on a task of its own, stopped
  between steps once the line changes, and is never asked of the engine.
  Requests reach the queue in the order they were started. A follow does
  its bookkeeping without waiting, so two from different tasks never
  interleave, and once the holder follows its latest worksheet after them,
  in either order, no stale request is left. A change asks nothing again
  of a line it does not reach.
  <!-- test: WorksheetTests.aChainOfThreeIsWorkedOutInOrderEachLineOnceTheLineAboveHasItsValue -->
  <!-- test: WorksheetTests.aFailedMiddleLineSaysSoAndTheLineBelowItSaysWhichInputFailed -->
  <!-- test: WorksheetTests.aLineChangedWhileTheEngineWorksSupersedesWhatItAskedAndShowsNoEarlierValue -->
  <!-- test: WorksheetTests.aRemovedLineHasItsRequestCancelledAndALateReplyIsSetAside -->
  <!-- test: WorksheetTests.aRequestThatEndsWithNoReplyWhileItsLineWaitsIsAskedAgain -->
  <!-- test: WorksheetTests.aWaitingLineOfTheNativeShapeIsWorkedOutNativelyAndNeverAskedOfTheEngine -->
  <!-- test: WorksheetTests.overlappingFollowsLeaveNoStaleRequestAndTheLatestIsAnswered -->
  <!-- test: WorksheetTests.aLongNativeWorkingOutIsStoppedOnceItsLineChanges -->
  <!-- test: WorksheetTests.whatTheNativeArithmeticAnswersIsNeverAskedAndAChangeElsewhereAsksNothingAgain -->
- Every change can be undone and redone, over whole worksheet values. A
  change that leaves the worksheet as it was makes no step, and changes
  that share a gesture, one after another, are one step: 50 edits in one
  drag are undone at once. Undo and redo give back each line's result as
  it was, asking the engine again only for a line that was waiting then.
  A reply from the engine makes no step, the last 200 steps are kept, and
  no identity is given again after an undo. The steps made are counted,
  and a change that joins a step or makes none, and undo and redo, leave
  the count as it is; so is the depth, the steps there are to undo,
  counting those let go past 200.
  <!-- test: WorksheetTests.everyKindOfChangeIsUndoneAndRedone -->
  <!-- test: WorksheetTests.fiftyChangesWithOneGestureAreUndoneInOneStep -->
  <!-- test: WorksheetTests.onlyChangesWithTheSameGestureOneAfterAnotherShareAStep -->
  <!-- test: WorksheetTests.aDragThatEndsWhereItBeganMakesNoStep -->
  <!-- test: WorksheetTests.aChangeAfterAnUndoLetsTheStepsUndoneGoAndARefusedChangeMakesNoStep -->
  <!-- test: WorksheetTests.atMostTwoHundredStepsAreKept -->
  <!-- test: WorksheetTests.undoGivesBackResultsAsTheyWereWithoutAskingTheEngineAgain -->
  <!-- test: WorksheetTests.aLineThatWasWaitingWhenItsStateWasLeftIsAskedAgainOnUndo -->
  <!-- test: WorksheetTests.noIdentityIsGivenAgainAfterAnUndo -->
  <!-- test: WorksheetTests.undoWhileTheEngineWorksCancelsWhatTheLineAskedAndGivesBackItsAnswer -->
  <!-- test: WorksheetTests.aDragWithTheEnginesAnswersInBetweenIsStillOneStep -->
  <!-- test: WorksheetTests.aStepIsCountedWhenItIsMadeAndNotWhenAChangeJoinsOneOrIsUndone -->
- A line that waits shows nothing, or the answer it had before a slider
  moved, dimmed, until it has waited 300 ms for one request, `LineProgress.delay`, measured on a clock its holder is given;
  then it shows that it waits, whether the engine still loads or works it out.
  Once it is answered, or asks something
  else, it shows nothing until it has waited the delay again. Of a line that
  needs the engine while that loads, VoiceOver says "Getting ready to work this out.", and
  of any other "Being worked out."
  <!-- test: WorksheetTests.theDelayIsThreeHundredMilliseconds -->
  <!-- test: WorksheetTests.aLineShowsItIsWorkingOnlyOnceTheDelayHasPassedForWhatItWaitsFor -->
  <!-- test: WorksheetTests.aLineAnsweredOrChangedIsLetGoAndShowsNothing -->
  <!-- test: WorksheetTests.aLineThatNeedsTheEngineSaysItIsLoadingAndOneOfNativeShapeDoesNot -->
- A cancel of what a line waits for is no step to undo. The line shows no
  value and says it was cancelled, and asks nothing while it asks the same;
  an edit to it, or a change to a value it uses, asks again. The engine
  stops what the line asked, a reply that comes anyway is set aside, and a
  line that uses the name it defines says the definition has no value. A
  cancel of a line that no longer waits for that request does nothing.
  <!-- test: WorksheetTests.aStoppedLineAsksNothingTheEngineStopsAndALateReplyIsSetAside -->
  <!-- test: WorksheetTests.aStoppedLineStaysStoppedWhileItAsksTheSameAndAnEditAsksAgain -->
  <!-- test: WorksheetTests.aLineThatNoLongerWaitsForTheRequestIsNotStopped -->
  <!-- test: WorksheetTests.aCancelMakesNoStepAndUndoGivesBackTheWorksheetBeforeTheLatestStep -->
- A worksheet is saved in one form, UTF-8 JSON in one spelling with its
  version, which `SavedForm.swift` documents: each line's tree in the
  tree's own encoded form, read back by the tree's reader, and each answer
  of the engine with what it was asked, but a sentence about the engine
  rather than the question, as that it could not load, and the answer to a
  Substitute whose replacement uses a name the worksheet defines, which is
  asked again; and the number that gives each plotted line its colour, which,
  when it is not one a worksheet gives, is let go without its line, as is a
  slider's range that is not one. What the
  graph gave for a point is not let go: a file that says it wrongly is refused. Reading works
  nothing out but a line that is one plain number, so a file of long lines of fractions is read at once: what
  the native arithmetic gives is worked out afterwards by the
  recalculation, each line waiting until then. It reads back as the
  worksheet that was saved, with how each answer was checked, whichever
  operation made a line and whatever an answer says;
  `fixtures/worksheet-version-5.json` is read as version 5. The same
  worksheet in version 4, which has no point of the graph, in version 3,
  which has no slider's range, in version 2, which has no plotted line, and in
  version 1, which said only whether an answer was checked and is read as each check symbolic,
  are read and saved again as version 4. Only a worksheet that holds a point
  of the graph, and no inequality's sign, is written in version 5, and only
  one with such a sign in a line in version 6, as
  `fixtures/worksheet-version-6.json` is. So an app that knows no later version
  than 4 opens every worksheet with neither, and keeps any other aside as it is.
  An earlier version that holds an inequality's sign is refused.
  <!-- test: WorksheetTests.theVersionSixFixtureReadsAsTheWorksheetWithAnInequalityItSaves -->
  <!-- test: WorksheetTests.onlyAWorksheetThatHoldsAnInequalityIsWrittenInVersionSix -->
  <!-- test: WorksheetTests.onlyAWorksheetThatHoldsAPointIsWrittenInVersionFive -->
  <!-- test: WorksheetStoreTests.aFileOfANewerVersionIsKeptBesideANewWorksheetAndNotWrittenOver -->
  <!-- test: WorksheetTests.theVersionFiveFixtureReadsAsTheWorksheetItSaves -->
  <!-- test: WorksheetTests.theVersionFourToTwoFixturesReadAsTheSameWorksheetWithoutWhatCameLater -->
  <!-- test: WorksheetTests.aRangeThatIsNoneASliderHasIsLetGoAndItsLineIsKept -->
  <!-- test: WorksheetTests.aSavedMarkThatIsNotOneRefusesTheFile -->
  <!-- test: WorksheetTests.aPlotThatIsNoneAWorksheetGivesIsLetGoAndItsLineIsKept -->
  <!-- test: WorksheetTests.theVersionOneFixtureReadsAsTheSameWorksheetCheckedSymbolically -->
  <!-- test: WorksheetStoreTests.aFileOfAnEarlierVersionIsOpenedAndSavedAgainInVersionFour -->
  <!-- test: WorksheetTests.anAnswerCheckedNumericallyIsSavedAndReadBackSo -->
  <!-- test: WorksheetTests.aLineMadeByEachOperationIsReadBackWithItsAnswer -->
  <!-- test: WorksheetTests.anAnswerWithEachSentenceAndEachCheckIsReadBack -->
  <!-- test: WorksheetTests.greekNamesAndEachConstantAreReadBackInALineAndInAnOperationsArguments -->
  <!-- test: WorksheetTests.aWorksheetIsReadBackWithTheEnginesAnswersAndWorksOutTheRestAgain -->
  <!-- test: WorksheetTests.anAnswerIsTakenBackOnlyForTheSameQuestionAndOnlyFromTheEngine -->
  <!-- test: WorksheetTests.aSentenceAboutTheEngineRatherThanTheQuestionIsNotKept -->
  <!-- test: WorksheetTests.anAnswerAskedWithANamesValueInPlaceIsNotSavedAndIsAskedAgain -->
  <!-- test: WorksheetTests.readingWorksNothingOutSoALongLineOfFractionsIsReadAtOnce -->
- What is said beside an answer is a set of kinds of remark, saved with it. A
  version before 7 has one name for all that an answer says, and has one for each
  set the engine says today, so a worksheet is still written with those, in the
  version it was: `fixtures/worksheet-version-4-remarks.json`, saved before a
  remark was a set, holds each of the 11, opens with the same sentences, and is
  saved again byte for byte. A worksheet with a set that has no name, which the
  engine does not say yet, is written in version 7, by its kinds, as
  `fixtures/worksheet-version-7.json` is.
  <!-- test: WorksheetTests.aWorksheetSavedBeforeARemarkWasASetSaysTheSameSentences -->
  <!-- test: WorksheetTests.aWorksheetWhoseEveryRemarkHasANameIsSavedAsItWas -->
  <!-- test: WorksheetTests.onlyAWorksheetWithARemarkThatHadNoNameIsWrittenInVersionSeven -->
  <!-- test: WorksheetTests.theVersionSevenFixtureReadsAsTheWorksheetItSaves -->
  <!-- test: WorksheetTests.aRemarkItsVersionDoesNotWriteIsLetGoAndTheLineAsksAgain -->
  <!-- test: EngineInterfaceTests.aRemarkIsASentenceForEachOfItsKindsAndOneForTheValuesThatAreNoSolutions -->
- A worksheet with an answer that says where it holds is written in version 8, as
  `fixtures/worksheet-version-8.json` is, and any other in the version it was. An
  earlier version does not say it, and an answer that says it there, or says what is
  no condition, is let go and its line asks again.
  <!-- test: WorksheetTests.theVersionEightFixtureReadsAsTheWorksheetItSaves -->
  <!-- test: WorksheetTests.onlyAWorksheetWithAnAnswerThatSaysWhereItHoldsIsWrittenInVersionEight -->
  <!-- test: WorksheetTests.whatIsNoConditionIsLetGoWithItsAnswerAndTheLineAsksAgain -->
- A worksheet with a line that is a chain, or one that holds a system, is written
  in version 9, as `fixtures/worksheet-version-9.json` is, and any other in the
  version it was. An earlier version that holds a system is refused. A chain in one
  was a line that did not read when it was saved: the file is opened, the line
  reads, and it is saved again in version 9.
  <!-- test: WorksheetTests.theVersionNineFixtureReadsAsTheWorksheetItSaves -->
  <!-- test: WorksheetTests.onlyAWorksheetThatHoldsAChainOrASystemIsWrittenInVersionNine -->
  <!-- test: WorksheetTests.anEarlierVersionHoldsNoSystemAndAChainInOneIsOpened -->
  <!-- test: WorksheetTests.aRowThatDefinesIsHeldAndTheWorksheetIsOpened -->
- A worksheet with an answer that no earlier version says is written in version 10, as
  `fixtures/worksheet-version-10.json` is, which holds one of every kind there is, and any
  other in the version it was. In version 10 each answer is written as its reply writes it.
  One that is none, or not to what its line asks, is let go whole, and the line is as one
  with no answer. An earlier version that asks for more than one name is refused.
  <!-- test: WorksheetTests.theVersionTenFixtureReadsAsTheWorksheetItSaves -->
  <!-- test: WorksheetTests.everyAnswerIsReadBackAndAnEarlierVersionIsWrittenWhereItSaysTheSame -->
  <!-- test: WorksheetTests.anEarlierFileIsWrittenInVersionTenOnlyWhileItHoldsSuchAnAnswer -->
  <!-- test: WorksheetTests.whatIsNoAnswerIsLetGoAndItsLineIsAsOneWithNone -->
  <!-- test: WorksheetTests.aVersionHoldsNoAnswerOfAnother -->
- An answer saved before version 10 does not say whether it is all there is. One to an
  equation with another letter is read as not known to be, and is shown, and saved again,
  as it was. Nothing is asked again.
  <!-- test: WorksheetTests.anAnswerSavedBeforeIsShownAsItWasAndNotTakenForTheWhole -->
  <!-- test: EngineInterfaceTests.anAnswerOfBeforeToAnEquationWithAnotherLetterIsNotKnownToBeWhole -->
- A saved file past 32,000,000 bytes is refused before anything in it is
  read; within that, one of a newer version is refused with a sentence
  before anything else in it is read, and its bytes are only read. A file
  cut short, in another spelling, with an identity given twice, a count
  past the worksheet's bounds, an origin with other than one argument for
  each of its operation's parameters, or a tree the tree's reader refuses,
  is refused whole with a sentence; an answer this reader does not read is
  let go and its line asks the engine again. No file traps the reader, and
  a tree nested 100,000 deep, or 40,000 templates deep, is refused on a
  512 KB stack.
  <!-- test: WorksheetTests.aNewerVersionIsRefusedWithASentenceBeforeAnythingElseInItIsRead -->
  <!-- test: WorksheetTests.everyShorterPrefixOfTheFixtureIsRefused -->
  <!-- test: WorksheetTests.aFileOverTheBoundIsRefusedBeforeItIsRead -->
  <!-- test: WorksheetTests.anotherVersionSpellingOrIdentityIsRefusedByName -->
  <!-- test: WorksheetTests.anOriginOfAnotherOperationSourceOrCountOfArgumentsIsRefused -->
  <!-- test: WorksheetTests.anOriginWithMoreArgumentsThanItsOperationTakesIsRefusedWithoutReadingThem -->
  <!-- test: WorksheetTests.aWorksheetAtTheBoundsIsSavedAndReadAndOnePastThemIsRefused -->
  <!-- test: WorksheetTests.aWorksheetPastTheBytesItMayTakeIsNotSaved -->
  <!-- test: WorksheetTests.aHostileFileNeverTraps -->
- The worksheet is saved in a folder of the app's own, off the main
  actor, once no newer change has come for a second on the clock the store
  is given, and at once when the app leaves the screen. A write puts the
  bytes beside the file, flushed to the disk, and renames them over it, so
  a write cut short leaves the last good file; one the disk refuses leaves
  the file as it was, and says so until a save succeeds. A file that
  cannot be opened, as one damaged, hostile or of a newer version, is kept
  aside under a name no earlier kept file has, beside a new worksheet, and
  a sentence says so; one that cannot be kept aside is never written over.
  <!-- test: WorksheetStoreTests.withNoFileANewWorksheetOfOneEmptyLineIsOpenedAndNothingIsSaid -->
  <!-- test: WorksheetStoreTests.aChangeIsSavedOnceNoNewerOneHasComeForTheDelayAndTheNextLaunchOpensIt -->
  <!-- test: WorksheetStoreTests.aWriteCutShortLeavesTheLastGoodFileAndTheNextSaveWritesOverIt -->
  <!-- test: WorksheetStoreTests.aWriteTheDiskRefusesLeavesTheFileAndSaysSoUntilASaveSucceeds -->
  <!-- test: WorksheetStoreTests.aFileOfANewerVersionIsKeptBesideANewWorksheetAndNotWrittenOver -->
  <!-- test: WorksheetStoreTests.aHostileFileIsKeptAndNeverOverAnEarlierKeptFile -->
  <!-- test: WorksheetStoreTests.aFileThatCannotBeKeptAsideIsNeverWrittenOver -->

- Each section lists the names its lines define, in order, once each, from
  the definition that stands: with its value, the first form of its line's
  answer or what it is defined as when the line is shown as typed; with
  neither while the line waits; and with its line's sentence when the
  definition failed. A function is listed with its parameters, as `f(x)`,
  and what it is defined as. A line that does not read, or that an operation made,
  defines nothing.
  <!-- test: WorksheetTests.eachSectionListsItsNamesInOrderWithTheirValues -->
  <!-- test: WorksheetTests.aFailedDefinitionIsListedWithItsSentenceAndASecondIsNotListed -->
  <!-- test: WorksheetTests.aFunctionIsListedAmongTheNamesWithItsParametersAndWhatItIs -->
  <!-- test: AppUITests.theVariablesPanelNamesAFunctionWithItsParameters -->
  <!-- test: WorksheetTests.aDefinitionStillWaitingHasNoValueAndNoSentence -->
  <!-- test: WorksheetTests.aLineThatDoesNotReadOrThatAnOperationMadeDefinesNothing -->
- A divider before a line is one change: the line and those after it in
  its section become a new untitled section after it, where the names
  start afresh; one undo takes it away. Which sections are folded away is
  how the worksheet is shown, not saved and no step to undo, and the
  section of the line the keypad edits is unfolded. Every section has a
  divider but the first while it is the only one and untitled.
  <!-- test: WorksheetTests.aDividerMovesTheLineAndThoseAfterItToANewSectionWhereTheNamesStartAfresh -->
  <!-- test: WorksheetTests.aDividerBeforeASectionsFirstLineLeavesItEmptyAndMovesEveryLine -->
  <!-- test: WorksheetTests.aDividerBeforeALineNotThereOrPastTheSectionsBoundIsRefused -->
  <!-- test: WorksheetTests.oneUndoTakesADividerAway -->
  <!-- test: WorksheetTests.aSectionFoldsAndUnfoldsAndRevealingALineUnfoldsItsSection -->
  <!-- test: WorksheetTests.everySectionHasADividerButALoneUntitledFirstOne -->
- Removing a line is one change, and takes its answer, its curve and its
  slider. The only line of a section takes the section and its divider, but
  for the only section, and the only line of a worksheet is replaced by an
  empty one; that one, empty and with no curve's mark, is not removed.
  Clearing is one change too, and leaves one untitled section with one empty
  line. One undo gives back every line, answer, curve, slider and title.
  <!-- test: WorksheetTests.aLineGoesWithItsCurveOrItsSliderAndAnUndoGivesBackBoth -->
  <!-- test: WorksheetTests.theOnlyLineUnderADividerTakesTheDividerInTheSameStep -->
  <!-- test: WorksheetTests.theOnlyLineIsReplacedByAnEmptyOneAndAnEmptyOneIsNotRemoved -->
  <!-- test: WorksheetTests.clearingLeavesOneEmptyLineAndAnUndoGivesBackEveryLine -->
  <!-- test: WorksheetTests.theKeypadGoesToTheLineBeforeOneRemovedAndFromTheFirstToTheNext -->
- `EXE` on a line moves to the line after it, through every section; on
  the last line it is one change, a new empty line after it, and on an
  empty last line it does nothing.
  <!-- test: WorksheetTests.onAnyLineButTheLastItMovesToTheLineAfterThroughSections -->
  <!-- test: WorksheetTests.onTheLastLineItStartsANewEmptyLineAfterItWhichOneUndoTakesAway -->
  <!-- test: WorksheetTests.onAnEmptyLastLineOrALineNotThereItDoesNothing -->
- A tap on an operation's badge, with a selection in a line, is one change:
  a new line beneath it, and beneath the lines badges made from it before,
  holding what the selection means as the whole line reads, made by the
  operation with the badge's arguments; the line acted on is left as it
  was, and one undo takes the new line away. An operation not offered on
  the selection, a selection not in the line, and a meaning that cannot be
  written as a line, are refused by name.
  <!-- test: WorksheetTests.aBadgeAddsALineBeneathMadeByItsOperationAndLeavesTheLineActedOnAsItWas -->
  <!-- test: WorksheetTests.aSecondBadgeGoesBeneathTheLinesTheFirstMade -->
  <!-- test: WorksheetTests.aTermIsTheLineItMeansInTheWholeLinesReading -->
  <!-- test: WorksheetTests.aBadgeNotOfferedOrASelectionNotInTheLineIsRefused -->
  <!-- test: WorksheetTests.aBadgeOnAFullWorksheetIsRefusedAndLeavesItAsItWas -->
  <!-- test: WorksheetTests.oneUndoTakesTheLineABadgeMadeAway -->
- A line's answer is shown in its forms, in order. A number the native
  arithmetic gave is shown exact, as maths, then as its decimal form,
  approximate only when its digits are cut short, then as a mixed number
  where there is one: 1/3 is `1/3` then `≈ 0.3333333333`, and 1/4 is `1/4`
  then `0.25`. The engine's forms come in its order, as maths; one it marks
  approximate that is a number is rounded to ten significant digits and is
  approximate, as `≈ 3.141592654` for π. Solutions it marks approximate are
  marked each for itself: one that holds a decimal is rounded, with ≈ in
  place of its =, and any other is as it was, so `x = 2, x ≈ 1.414213562`,
  and one that rounds to 2 is `x ≈ 2` beside it. A number with a rounded
  part too large or too small to write in place, as `√2·10⁴⁰·i`, has a power
  of ten in it, and no digit past the ten shown. A form that cannot be written is
  left out, and a result with none says so. A negative decimal is drawn with
  a minus sign. A negative coefficient is drawn whole, as `1 − 2x`, and
  `9 − 8x` for `9 − xa` with `a := 8`.
  <!-- test: WorksheetTests.oneLessTwoXGivenBackAsItWasRepeatsTheLineAndNineLessEightXIsDrawnSo -->
  <!-- test: SymPyEngineTests.aNegativeCoefficientFromTheRealEngineIsDrawnWhole -->
  <!-- test: AppUITests.aNegativeDecimalIsDrawnWithAMinusSignAndReadAsItIsWritten -->
  <!-- test: WorksheetTests.aThirdIsExactThenApproximateAndAQuarterIsExactThenExact -->
  <!-- test: WorksheetTests.aFractionAboveOneEndsWithItsMixedNumber -->
  <!-- test: WorksheetTests.anApproximateNumberFromTheEngineIsRoundedAndMarked -->
  <!-- test: WorksheetTests.theEnginesFormsAreMathsInTheOrderItGaveThem -->
  <!-- test: WorksheetTests.onlyASolutionThatHoldsADecimalIsMarkedRounded -->
  <!-- test: WorksheetTests.aSolutionThatRoundsToAWholeNumberIsStillMarkedRounded -->
  <!-- test: WorksheetTests.aHugeATinyAndAComplexSolutionAreShownToTheDigitsADecimalHas -->
  <!-- test: WorksheetTests.aFormThatCannotBeWrittenIsLeftOutAndWithNoneTheLineSaysSo -->
  <!-- test: WorksheetTests.aLineWithNoValueHasNoForms -->
- A line typed whose answer says only the line again, every form maths
  that reads as the line does, as `x² − 1` given back as it was, shows a
  quiet mark in place of the answer; for a definition, its value is
  compared, and a fraction's sign may be on its top in one and before it in
  the other. An answer with any other form, as `1/3` with its decimal, or
  one that reads otherwise, as `3x` for `2x + x`, is drawn as it is.
  <!-- test: WorksheetTests.xSquaredLessOneGivenBackAsItWasRepeatsTheLine -->
  <!-- test: WorksheetTests.aFractionRepeatsTheLineWhicheverSideOfItsTopTheSignWasTyped -->
  <!-- test: WorksheetTests.twoXPlusXGivenAsThreeXDoesNotRepeatTheLine -->
  <!-- test: WorksheetTests.aThirdWithItsDecimalAndALineWithNoAnswerDoNotRepeatTheLine -->
  <!-- test: AppUITests.xSquaredLessOneGivenBackAsItWasIsNotDrawnAgain -->
- A number with no name in it whose answer says only the line again, as √2, ln 2,
  sin 1 or π, shows its decimal in place of that mark, as `≈ 1.414213562`, and
  so does a definition of a name as such a number. The answer stays exact: where a
  name defined as √2 is used it is √2, and Variables has it so. The decimal is a
  request of its own to the engine, made with no tap once no line waits for a
  result, so it holds none up: the mark is there until it comes, a line typed
  meanwhile goes ahead of it, and it is asked for again after that. It is saved. A
  number that has none, as 1 + i, keeps the mark, as does a line with a
  name in it. A decimal is as tall as the digits of maths are, so a row is no
  taller as it comes. `make test-ui` types a name defined as √2, and its square, which is 2.
  <!-- test: WorksheetTests.aNumberAsSimpleAsItCanBeAsksForItsDecimalAndIsShownAsThat -->
  <!-- test: WorksheetTests.aNameDefinedAsTheRootOfTwoIsThatExactlyWhereItIsUsed -->
  <!-- test: WorksheetTests.aLineWithANameAndANumberTheNativeArithmeticGivesAskForNoDecimal -->
  <!-- test: AppUITests.theRootOfTwoIsShownAsItsDecimalWithNoTapAndTheNextLaunchHasIt -->
  <!-- test: AppUITests.anotherLineGoesAheadOfADecimalWhichIsAskedForAgainAfterIt -->
  <!-- test: AppUITests.aNumberWithNoDecimalKeepsTheMarkAndDoesNotAskAgain -->
  <!-- test: AppUITests.aNumberWrittenAsTextIsAsTallAsTheDigitsOfMaths -->
- A line is shown in its answer's first form; a tap turns it to the next,
  and after the last back to the first, and a line whose answer changes is
  shown in its first form again. Which form is shown is not saved and is
  no step to undo.
  <!-- test: WorksheetTests.aTapTurnsALineThroughItsFormsAndBackToTheFirst -->
  <!-- test: WorksheetTests.aLineWithOneFormOrNoneIsNotTurned -->
  <!-- test: WorksheetTests.aLineWhoseAnswerChangesIsShownInItsFirstFormAgain -->

## Plotting

A plotted line's curve is sampled through the engine.

- A curve is a set of separate runs of points over a window. A run ends where
  the function has no value, so √x starts at 0.
  <!-- test: PlottingTests.aRunEndsWhereTheFunctionHasNoValue -->
- 1/(x − p) and 1/(x − p)² have two runs, and tan x breaks at each
  asymptote, over poles spread across windows 2 to 200 across and 4 to 100
  tall. ⌊x⌋ breaks at each step over ±10 by ±5 and over ±100 by ±100.
  <!-- test: PlottingTests.aPoleBreaksAt40PlacesInEachOf45Windows -->
  <!-- test: PlottingTests.aPoleBreaksAtAThousandPlacesInAWideTallWindow -->
  <!-- test: PlottingTests.aTangentBreaksAtEachAsymptoteIn45WindowShapes -->
  <!-- test: PlottingTests.aReciprocalHasTwoRunsAboutEachOfSixPoles -->
  <!-- test: PlottingTests.aPoleWithBothSidesUpBreaks -->
  <!-- test: PlottingTests.aTangentBreaksAtEachAsymptoteIn96Windows -->
  <!-- test: PlottingTests.aJumpBreaksAndEachSideIsLevelToIt -->
- A curve that is steep but continuous, such as e^(20x) or atan(1000x), is
  one run, as are atan(1000(x − p)) and the cube root of x − p in the same
  windows, and each of 150 sine waves from sin 5x to sin 10⁷x.
  <!-- test: PlottingTests.aSteepPieceThatCrossesZeroIsJoinedIn45WindowShapes -->
  <!-- test: PlottingTests.aSteepButContinuousCurveIsOneRun -->
  <!-- test: PlottingTests.aSineWaveHoweverFastIsOneRun -->
- A curve asks for at most 2,000 points in at most 13 calls, and the same
  function in the same window gives the same curve.
  <!-- test: PlottingTests.aCurveAsksForNoMoreThanItsMostPointsAndCalls -->
  <!-- test: PlottingTests.theSameFunctionInTheSameWindowGivesTheSameCurve -->
- A window pans, and zooms about a point that stays where it is.
  <!-- test: PlottingTests.aPanMovesBothSpans -->
  <!-- test: PlottingTests.aZoomKeepsItsPointWhereItIs -->

Where an expression in x and y is 0, and where it is below 0, is sampled in a
window. An equation or an inequality in x and y is drawn from that.

- An equation in x and y with no height gives the difference of its sides, if x
  or y is in it and no other name is. A line with a height keeps that.
  <!-- test: OperationsTests.anEquationInXAndYWithNoHeightHasTheDifferenceOfItsSides -->
- An inequality gives the difference that is below 0 where it holds. Plot gives
  each name but x and y that such a line needs a value of 1, as it does for a
  curve.
  <!-- test: OperationsTests.anInequalityHasTheDifferenceThatIsBelowZeroWhereItHolds -->
  <!-- test: WorksheetTests.anEquationInXAndYHasEachOtherNameDefined -->
- The engine gives an expression's value at up to 2,000 places in the plane a
  request, as it gives heights, for an expression of up to 200 nodes, and at
  fewer for a longer one: 400 for one of 1,000. No pass has a drawing of a
  longer one, as what it asks for at once is refused.
  <!-- test: EngineInterfaceTests.aRequestForPlacesInThePlaneHasASecondNameAndARiseForEachPoint -->
  <!-- test: PlottingTests.aPlaneSamplersCallAsksForBothCoordinatesOfEachPlace -->
  <!-- test: PlottingTests.aLongExpressionIsAskedForAtFewerPlacesARequest -->
  <!-- test: PlottingTests.aCallOfSeveralRequestsEndsWhereOneOfThemDoes -->
  <!-- test: SymPyEngineTests.theMostPlacesOfALongExpressionAreAnswered -->
  <!-- test: SymPyEngineTests.placesInThePlaneHaveTheirValuesAndTheTimeIsRead -->
- A curve is runs of places where the expression is 0. x² + y² = 4 is one
  closed run. xy = 1 and y = 1/x are two, x/y = 1 is y = x with a gap at the
  origin. |x|/x = 0 has no curve, and y = ⌊x⌋ has a run for each step.
  <!-- test: PlottingTests.aCircleIsOneClosedRunOfPointsOnIt -->
  <!-- test: PlottingTests.noSegmentCrossesAPoleWrittenAsAQuotientOrAProduct -->
  <!-- test: PlottingTests.aJumpOverZeroIsNoCurve -->
  <!-- test: PlottingTests.aSideIsToldForARootAPoleAJumpOrTheEndOfADomain -->
- No run crosses a pole of y = 1/(x − p), of tan x or of tan(xy) in the windows
  tried. A run can pass over a pole where the two sides of the curve there are
  nearer than half a cell, or where there are other poles nearer than a cell, as
  those of y = tan x from −1000 to 1000.
  <!-- test: PlottingTests.noSegmentCrossesAPoleOfAReciprocal -->
  <!-- test: PlottingTests.aPoleIsPassedOverOnlyWhereACurvesSidesAreNearerThanHalfACell -->
  <!-- test: PlottingTests.noSegmentCrossesAnAsymptoteOfATangent -->
  <!-- test: PlottingTests.noSegmentCrossesACurvedPole -->
  <!-- test: PlottingTests.aTangentIsDrawnAwayFromItsRootsAndInAWideWindow -->
- y = atan(1000x) and y = e^(20x) are each one run. Two curves that cross, as
  x² = y², are drawn to within a cell of where they do, and two that nearly do,
  as the branches of xy = 0.0001, are kept apart. Those nearer than about a tenth
  of a cell are drawn as if they crossed.
  <!-- test: PlottingTests.aSteepButContinuousCurveIsOneRun -->
  <!-- test: PlottingTests.whereACurveCrossesItselfItIsDrawnThrough -->
  <!-- test: PlottingTests.twoBranchesThatNearlyMeetAreJoinedTheRightWay -->
- sin x = sin y about (π/2, π/2) and cos x = cos y about the origin are each a
  cross in windows as narrow as 0.000001. Narrower than about 0.00000001 doubles
  no longer tell the sides apart, and what is drawn is what they say. A jump
  over 0 between values nearer it than 0.00000000000005 can be drawn as a line
  there.
  <!-- test: PlottingTests.whereTwoCurvesCrossIsDrawnUntilDoublesNoLongerTellThem -->
- A curve that all but touches the side of a cell, as sin x + cos y = ½ does near
  (−10.93, 4.19), has no gap there.
  <!-- test: PlottingTests.aCurveThatAllButTouchesACellsSideHasNoGapThere -->
- A curve goes on beside a pole until it is within a cell of it, so one that
  climbs beside it can stop short of the window's edge. With many such branches
  a fine pass has not the places to follow them all, and they end further from
  it, as those of y = tan(5x) from −10 to 10 do. Where curves are packed
  close, as those of sin(xy) = ½ far from the axes, it can leave gaps in them, and
  is still said to be whole. A curve can end up to a cell
  from a jump or the end of its domain. A fine pass has at most 260 cells each
  way.
  <!-- test: PlottingTests.moreBranchesThanThereArePlacesForEndShort -->
  <!-- test: PlottingTests.eachBranchOfATangentGoesOnUntilItIsWithinACellOfItsPole -->
  <!-- test: PlottingTests.aCurveEndsWithinACellOfWhereItsDomainDoes -->
- A curve along which the expression does not change sign, as (x − y)² = 0, is
  not seen. A loop that lies whole between the places first looked at is seen
  only where the expression comes near 0 at those, so a circle of radius 2 is
  not in a window some hundreds across. Two branches nearer than a cell, as those
  of x|y| = 1 far out, can be missing too, and nothing says so.
  <!-- test: PlottingTests.aCurveWithNoChangeOfSignIsNotSeen -->
  <!-- test: PlottingTests.aLoopSmallerThanACellIsFoundWhereTheExpressionComesNearZero -->
- A region is closed outlines that do not overlap, so it is filled as one path.
  They run along the curve by the curve's own points, and along a break, where
  there is no curve. In the cell where a curve crosses itself the two can be
  part of a cell apart. A region does not say whether its edge is in it.
  <!-- test: PlottingTests.aPlaceIsInTheRegionWhereTheInequalityHoldsAndNowhereElse -->
  <!-- test: PlottingTests.aRegionsAreaIsThatOfWhatItSays -->
  <!-- test: PlottingTests.aRegionRunsAlongTheCurveByTheCurvesOwnPoints -->
  <!-- test: PlottingTests.aRegionEndsAtABreakAndTheCurveDoesNotRunAlongIt -->
  <!-- test: PlottingTests.aRegionReachesTheEndOfTheDomainAndNoFurther -->
- A coarse pass asks for at most 36,225 places in 53 calls and a fine one for
  100,225 in 149. Where that is too few, as for sin(xy) = ½ from −20 to 20,
  nothing is given, and it is said not to be whole. A coarse pass can be whole
  and lack what a fine one shows, but where it would lack nearly all of one side,
  as y = tan x does from −4 to 7 by 12 to 19, it gives nothing.
  <!-- test: PlottingTests.aCoarsePassGivesNothingWhereItWouldLackMostOfTheCurve -->
  <!-- test: PlottingTests.aPassAsksForNoMoreThanItsMostPlacesAndCalls -->
  <!-- test: PlottingTests.whatIsTooCloseTogetherIsNotDrawnAndIsSaidNotToBeWhole -->
- A wave faster than the first places, as sin x = sin y from −800 to 800, would
  be drawn as a slower one. One more place in each of the largest cells is looked
  at, and where too many are not on the side of 0 that the drawing has them on,
  nothing is given. That is so too of loops a fine pass had not the places to look
  for, as those of cos x + cos y = 1 from −100 to 100. One that fewer than
  16 of those places find on its other side, as cos x + cos y = 1.99 from −800 to
  800, is given as some of its loops, each where it is, and said to be whole.
  <!-- test: PlottingTests.ofLoopsFarSmallerThanACellSomeAreDrawnWhereTheyAre -->
  <!-- test: PlottingTests.aWaveFasterThanTheLatticeIsNotDrawnAsASlowerOne -->
  <!-- test: PlottingTests.loopsAPassSeesTooFewOfAreNotDrawn -->
  <!-- test: PlottingTests.aWaveSomeCellsWideIsDrawn -->
- The widest and narrowest windows there are, and those far from 0, are looked
  at as any other.
  <!-- test: PlottingTests.aWindowOfAnySizeAnywhereIsLookedAtOnALatticeOfItsOwnSize -->
- A pan leaves the points where they were, and a cancelled pass makes no other
  call.
  <!-- test: PlottingTests.aCurveKeepsItsPointsAsTheWindowPans -->
  <!-- test: PlottingTests.aFailureEndsItAndACancelledTaskAsksForNothing -->

- The points marked on a curve are looked for where its samples change sign or
  turn and at the ends of its runs, in the window alone, in up to 128 places,
  those nearest the middle. Each is first given as a decimal unless it is at a
  rational number, and in a second step, which may take long, again with its
  exact form when the engine has one. It is
  the same point then: its identity and where it is drawn do not change. An
  exact form that is of another kind, or that does not agree with the decimals
  there were to more digits than are shown, is not taken.
  <!-- test: PlottingTests.eachRootAndTurningPointHasAPlaceAndOneAlone -->
  <!-- test: PlottingTests.aFastWaveIsLookedInNearTheMiddleAlone -->
  <!-- test: PlottingTests.aPointFarAboveOrBelowTheWindowHasNoPlace -->
  <!-- test: PlottingTests.theRootsComeAsDecimalsAndThenExactlyAndKeepTheirIdentity -->
  <!-- test: PlottingTests.aWrongExactFormIsNotTaken -->
  <!-- test: PlottingTests.anExactFormThatIsNotForOnePointAloneIsNotTaken -->
  <!-- test: PlottingTests.aPointThatIsGivenTwiceIsOneWithItsExactForm -->
  <!-- test: PlottingTests.aTurningPointIsARootOnceItsHeightIsShownToBeZero -->
- A curve marked once in a window is not asked about there again, so a graph
  left alone leaves the engine idle. While the expression is the same, its
  points in another window are exact from the start where they were before, and
  exact forms the engine did not have, or that ran out of time, are not asked
  for again. That is so of a marking cut short, too, as by a pan: it keeps what
  it had learned. Past 1,024 points of an expression only those in the window
  are remembered, and past 128 curves the one marked longest ago is forgotten.
  Each two whose meetings are marked count as one more, so with 16 curves and
  every two of them there are 136, and some are asked about again. Those that
  were stopped for lines or curves three times are, when they are next looked
  for, in the same window or another. A window has no more points looked for
  once it has 256 or has asked for them 48 times.
  <!-- test: PlottingTests.aGraphLeftAloneAsksTheEngineNothingMore -->
  <!-- test: PlottingTests.anotherWindowOfTheCurveKeepsWhatIsKnown -->
  <!-- test: PlottingTests.aMarkingCutShortKeepsWhatItLearned -->
  <!-- test: PlottingTests.thePointsOfACurveAreNotRememberedWithoutEnd -->
  <!-- test: PlottingTests.theCurveMarkedLongestAgoIsForgottenPastSoMany -->
  <!-- test: PlottingTests.exactFormsThatWereStoppedAreAskedForWhenTheCurveIsNextMarked -->
  <!-- test: PlottingTests.markingACurveLeavesASamplingOfItWhole -->
  <!-- test: PlottingTests.exactFormsThatTookTooLongAreNotAskedForAgain -->
  <!-- test: PlottingTests.aCurveSampledAnewEndsItsMarkingAndItIsMarkedAgain -->
  <!-- test: PlottingTests.noMoreAreLookedForOnceThereAreSoManyOrItHasAskedSoOften -->
- Where two curves meet is looked for in samples of their difference, and given
  as the points of one curve are: each point is on both, keeps its identity,
  and has its exact form when the engine has one. Two that are drawn as one
  along five samples or more are asked about, and said to be the same along
  that stretch, less a sample at each end, once the engine shows it.
  <!-- test: PlottingTests.whereTheyMeetIsGivenAsDecimalsAndThenExactlyOnBothCurves -->
  <!-- test: PlottingTests.eachRequestIsOfBothCurvesOverTheFirstsVariable -->
  <!-- test: PlottingTests.aStretchAlongWhichTheyAreTheSameIsSaidOnceItIsShown -->
  <!-- test: PlottingTests.curvesThatAreOnlyNearAreNotSaidToBeTheSame -->
  <!-- test: PlottingTests.aHeightThatIsShownToBeZeroIsGiven -->
- Where the rows of a system cross is read from the engine's answer to it alone: each
  solution with a number for x and one for y is a point, with its exact place and its decimals, or
  the decimals alone where the answer is in them. One that is not real, that other letters
  are in, or that has no end is none, and is said. The real engine's answers
  to 240 pairs of lines drawn at random, and the marks made of such answers, are held to
  Cramer's rule in whole numbers.
  <!-- test: PlottingTests.aPairIsAPointOfEveryRowWithItsExactPlace -->
  <!-- test: PlottingTests.anAnswerInDecimalsIsMarkedAtThem -->
  <!-- test: PlottingTests.aCircleAndALineAreMarkedAtEachPlaceTheyCross -->
  <!-- test: PlottingTests.whatIsNoPlaceIsNotMarkedAndSaysWhy -->
  <!-- test: SymPyEngineTests.twoHundredAndFortyPairsOfLinesAreSolvedWhereTheyCross -->
  <!-- test: SymPyEngineTests.aCrossingAtARootComesWithItsDecimals -->
  <!-- test: PlottingTests.twoHundredAndFortyPairsOfLinesAreMarkedWhereTheyCross -->
- A system is asked for ahead of the curves, and gives way to every line. One that
  takes more than a second lets the curves be drawn and is asked for again after them, for
  up to ten seconds, and is then said to take too long.
  <!-- test: PlottingTests.theEngineIsAskedTheRequestItselfAndThenItsDecimals -->
  <!-- test: PlottingTests.aSystemThatTakesLongLetsTheCurvesInAndIsThenGivenUp -->

- A graph's grid lines are at multiples of 1, 2 or 5 times a power of ten,
  far enough apart for their labels, in windows from the narrowest there is to
  the widest, and each label is written exactly.
  <!-- test: PlottingTests.theStepSuitsTheWindow -->
  <!-- test: PlottingTests.atAnyZoomTheMarksAreEvenInsideTheSpanAndRoomForTheirLabels -->
  <!-- test: PlottingTests.aNumberIsWrittenExactlyAndPastSevenPlacesAsAPowerOfTen -->

Breaks are found from samples, so some are missed, and there the curve is
joined: a jump less than about two and a half times the curve's own change
over a step of the first samples; poles or steps too many to search for, as
in most windows 320 across for tan x and many 200 across for 1/cos²x; steps
that are off the screen; and, with both sides up, some poles gentler than
1/|x| and one within a step of the window's edge, drawn as a spike. Two
poles close together may be joined as well, about half of such pairs at 0.4% of
the window's width apart and almost none at 0.8%, and so may a pole so weak
that it stands out from the curve about it only within a step, as the second
of 1/((x − 2.18)(x − 56.37)) in a window ±90 by ±19. A spike or a hole narrower
than a step may not be seen. A continuous curve can be parted where it is too
steep to tell from a jump, as the 21st root of x is at 0, and by chance a wave
far too fast for the samples.

## Graph

The curves the tests draw are functions written in Swift, but for one test of
the engine's queue over a scripted engine.

- The graph draws axes, a grid with labels, and each curve cut to the view, in
  a colour and a dash that no other of the first twelve has.
  <!-- test: GraphTests.theStartingWindow -->
  <!-- test: GraphTests.aWindowWithBothAxesOffTheScreen -->
  <!-- test: GraphTests.aWindowAHundredTimesAsWide -->
  <!-- test: GraphTests.aPoleIsCutToTheView -->
  <!-- test: GraphTests.twelveStylesDiffer -->
- An equation in x and y is drawn as its curve, and an inequality as the region
  where it holds, shaded under the grid in the line's colour, with its edge
  dashed for < and > and solid for ≤ and ≥ whatever the line's own dash. Its
  line's mark is a small square of the region with the same edge. Neither can be
  traced, and no point is marked on it but where the rows of a system cross.
  <!-- test: GraphTests.aRegionIsShadedOnItsSideAndItsEdgeIsDashedIfItIsNotInIt -->
  <!-- test: GraphTests.anEquationIsItsCurveWithNothingShadedAndItsStylesDash -->
  <!-- test: GraphTests.aRegionFarWiderThanTheViewFillsItAndNoPointOfItsPathIsFarFromTheView -->
  <!-- test: GraphTests.anInequalitysMarkIsASquareOfItsRegionWithItsEdge -->
  <!-- test: AppUITests.anInequalityShadesARegionWhoseMarkIsASquareAndLeavesWithIt -->
- Such a drawing moves with the window and stays until a coarse pass over the
  newest has ended, and a fine one follows if the window has not changed since.
  A window passed while a coarse pass runs is not looked at, and a fine pass is
  stopped by any change. A value that changes keeps the last drawing until its
  own is ready, and a line that is edited does not.
  <!-- test: GraphTests.aCoarsePassIsDrawnAndThenAFineOne -->
  <!-- test: GraphTests.theDrawingStaysWhileTheWindowMovesAndNoWindowPassedIsLookedAt -->
  <!-- test: GraphTests.aFinePassIsStoppedByAChangeOfTheWindow -->
  <!-- test: GraphTests.aNewValueKeepsTheDrawingUntilItsOwnIsReadyAndANewLineDoesNot -->
  <!-- test: GraphTests.aLineThatComesToHaveAHeightHasNoRegionLeft -->
- Where a fine pass has too much to look at the last drawing stays, and the line
  says "This is too detailed to draw here. A closer view may show it." until one is drawn. One
  the engine cannot work out says why.
  <!-- test: GraphTests.oneTooDetailedKeepsTheLastDrawingAndSaysSoUntilOneIsDrawn -->
  <!-- test: GraphTests.oneTheEngineCannotWorkOutSaysWhyAndIsNotAskedForAgainInThatWindow -->
- The horizontal axis is x, and has no label of its own, unless a curve drawn
  is over another name; then every name the curves drawn are over is written
  at an end of it, as "x, t", and VoiceOver reads them.
  <!-- test: GraphTests.theHorizontalAxisIsTheNamesTheCurvesAreOver -->
- Labels are beside their axis, or along the nearest edge when it is off the
  screen, and none is over another. They grow with the reader's text size, to an
  eighth of the graph's height or width, and to less where each axis would not
  have two numbers in it, by which its scale is read; at the usual text size they
  are as large as the system's caption, and nearer one another in a graph so low
  that its vertical axis would have none.
  <!-- test: GraphTests.inALowViewTheVerticalAxisStillHasNumbers -->
  <!-- test: GraphTests.inTheLargestTextEachAxisHasTwoNumbersAndNoneHidesMuchOfTheGraph -->
  <!-- test: GraphTests.atTheUsualTextSizeTheLabelsAreAsTheyAre -->
  <!-- test: GraphTests.labelsAreOnTheScreenAndApart -->
  <!-- test: GraphTests.labelsAreAtTheEdgeNearestAnAxisThatIsOffTheScreen -->
- No number is under the dot of a marked point. Each is far enough from its axis
  for the dot of a root, or of a point that turns, on the axis to be clear of it,
  selected or not. One that another dot would cover is on the other side of its
  axis while it would, and there is none where that is covered too.
  <!-- test: GraphTests.noNumberIsUnderAMarkedPoint -->
- A curve is whole where it passes behind a label: only the label's own
  characters, with a thin dark edge, are over it.
  <!-- test: GraphTests.aCurveIsWholeWhereItPassesThroughANumberAndTheNumberIsRead -->
- The starting window is x from −10 to 10 with 0 in the middle, and a unit of
  y as long as a unit of x. Where higher or lower holds more of the points to mark
  with x from −5 to 5, it is there, with the horizontal axis if there is room for
  both: roots, turning points and places where two of the first six curves meet, as
  the samples show them. Where a graph is too low for all of them it shows more
  both ways, by as little as holds them, and up to twice as much; where that is not
  enough it holds the most it can. The crossings of a system count with those, and where
  one is still outside, 0 is in the middle and it shows as much as has every one in it.
  <!-- test: GraphTests.itHoldsTheTurningPointsOfASineLiftedOffTheAxisAndTheAxis -->
  <!-- test: GraphTests.itIsAboutTheAxisUnlessMorePointsAreElsewhere -->
  <!-- test: GraphTests.itHoldsWhereTwoCurvesMeet -->
  <!-- test: GraphTests.aLowGraphShowsMoreWhereThatHoldsThemAll -->
  <!-- test: GraphTests.theGraphOpensOnTheCrossings -->
- It is found once every curve has been sampled and every system answered, before a lone one is drawn, and
  again on a double tap and where the graph's size changes much, as when the phone is
  opened. A slider, or a curve added to others, does not move it. A window moved or
  scaled by hand stays.
  <!-- test: GraphTests.theWindowIsFoundBeforeTheCurveIsDrawnAndStaysAsTheCurveMoves -->
  <!-- test: GraphTests.itIsFoundAgainForAnotherSizeAndNotForOneALittleLower -->
  <!-- test: GraphTests.aDoubleTapShowsItAgainFromFarAwayAndANewCurveInAGraphWithNoneHasItsOwn -->
- A drag moves the window with the finger, a pinch
  scales it about the place between the fingers, and a double tap shows the
  starting window. A drag of one finger moves it as far as the finger has moved since
  it went down, less the 10 points before the system takes it for a drag, also where
  the app was busy and is told of it only once it is over. The tests named here
  make these moves in code. `make test-ui-graph` makes the pinch, about a marked point
  away from the graph's middle, the double tap, and a drag while the app is held up
  for the whole of it, by touch, in a simulator.
  <!-- test: GraphTests.aDragMovesTheWindowWithTheFinger -->
  <!-- test: GraphTests.aDragBeginsWithWhatTheFingerMovedPastTheFirstTenPoints -->
  <!-- test: GraphTests.aPinchZoomsAboutTheFingersAndADoubleTapShowsTheStartingWindow -->
  <!-- test: GraphTests.noGestureMakesAWindowThatIsNotOne -->
  <!-- test: GraphTests.aViewOfAnotherShapeKeepsTheMiddleAndTheUnitsAlike -->
- A finger held on or near a curve shows a point on it, which follows the finger
  along that curve however near another is, and keeps the distance across it
  began with. A press held away from every curve does nothing, and a drag that
  starts on one pans. The point is at a round number, no finer than a point of
  the screen. At a jump it is on one side or the other, and in a gap it goes out.
  <!-- test: GraphTests.aFingerHeldNearACurveTracesItAndOneAwayFromAnyDoesNot -->
  <!-- test: GraphTests.thePointFollowsTheFingerAlongItsCurveAtRoundNumbers -->
  <!-- test: GraphTests.atAJumpThePointIsOnOneSideOrTheOtherAndInAGapThereIsNone -->
- Beside the point is its place along the axis, exact, and its height once the
  engine has worked it out for that very number, with ≈ when the digits are not
  the whole of it or the curve is of an approximate answer. No height of
  another number is shown while it is waited for, and none is read off the
  drawing. It says so where the curve has no value, and where the height could
  not be worked out, as in two seconds from when the engine begins on it. Lines
  go first, so once none has been there for a second it says that it waits for
  a line to finish, or that it is still being worked out, until the height
  comes or the trace ends. VoiceOver says the same.
  <!-- test: GraphTests.aHeightIsSaidOnceItComesAndNeverThatOfAnotherNumber -->
  <!-- test: GraphTests.noHeightOfAnApproximateCurveIsSaidToBeWhole -->
  <!-- test: GraphTests.aSlowHeightIsStoppedOnceTheFingerHasMovedOnAndNotBefore -->
  <!-- test: GraphTests.aHeightBehindALineSaysSoAfterASecondUntilItComes -->
  <!-- test: GraphTests.aSlowHeightWithNoLineBeforeItIsBeingWorkedOutAndEachBlankCountsAnew -->
- The point and what is said of it stay when the finger lifts, until the graph is
  touched, the curve changes or the window moves. What is said is in the graph,
  clear of the finger wherever there is room.
  <!-- test: GraphTests.aTraceLeftStaysUntilTheGraphIsTouchedItsCurveChangesOrTheWindowMoves -->
  <!-- test: GraphTests.aSecondFingerDoesNotEndATraceAndAnEndedOneIsNotFollowed -->
- VoiceOver has an element for each curve drawn, inside the graph. Adjusting it
  moves the point a step along the curve, and the coordinates are read.
  <!-- test: GraphTests.aCurveIsTracedAStepAtATimeFromTheMiddleToTheEdges -->
  <!-- test: GraphTests.theElementOfACurveIsInsideTheGraphWhereverItsPointIs -->
- What is drawn moves with the window at once, and the curve is sampled for
  the newest window in the background. One sampling of a curve runs at a time,
  a window passed while it runs is not sampled, and no curve is drawn after a
  newer one. Each sampling asks the engine as a newer window of its curve.
  Until a new sampling ends, what a drag brings into view has no curve in it.
  <!-- test: GraphTests.aDragMovesWhatIsDrawnBeforeItIsSampledAgain -->
  <!-- test: GraphTests.duringALongDragASlowCurveIsStillDrawnAndTheWindowsPassedAreNotSampled -->
  <!-- test: GraphTests.aCurveIsDrawnFromASamplingWhoseWindowHasMovedOnUntilTheNextIsDone -->
  <!-- test: GraphTests.aSamplingWhoseWindowIsLeftBehindIsCancelledAndNeverDrawn -->
  <!-- test: GraphTests.throughTheQueueTheNewestLineAndWindowAreDrawn -->
- A curve whose line is edited goes at once, with any sampling of it, and is
  drawn again once the new one is sampled. One whose line stands while a value
  it uses changes stays drawn until it is sampled with the new value, or goes
  when it has no curve with it.
  <!-- test: GraphTests.aCurveWhoseLineIsEditedGoesAtOnceAndIsNeverDrawnAsItWas -->
  <!-- test: GraphTests.aCurveWithAValueThatChangesEveryFrameIsDrawnAsItGoes -->
  <!-- test: GraphTests.aCurveTakenAwayIsNotDrawnWhenItsSamplingEnds -->
- The graph asks for the points marked on its curves once it is on the screen
  and has been still for 250 ms with every curve sampled for its window: first
  those of each curve, then where each two of the first 6 curves meet, and then
  the exact forms of all of them. A graph that is left alone, hidden and shown
  again, or given the curves it has asks the engine for nothing more, unless
  exact forms were given up to let a line be worked out, or something else asked
  of a curve cut its points short: those are asked for after the next answer.
  Two level lines are not asked about.
  <!-- test: GraphTests.aGraphLeftAloneIsMarkedOnceAndThenAsksNothing -->
  <!-- test: GraphTests.nothingIsAskedWhileItMovesOrIsOffTheScreen -->
  <!-- test: GraphTests.thePointsOfEveryCurveComeBeforeAnyExactFormAndSixCurvesAreMet -->
  <!-- test: GraphTests.exactFormsGivenUpForALineAreAskedForAfterIt -->
  <!-- test: GraphTests.pointsThatAreCutShortAreAskedForAfterTheNextAnswer -->
  <!-- test: GraphTests.aCurveThatCannotBeMarkedIsDrawnWithNoneAndIsNotAskedAboutAgain -->
- A system's crossings are asked for as soon as the graph shows it, and again once a
  change of it has rested for 250 ms. They go as soon as it changes, and no move of the
  window asks for them again.
  <!-- test: GraphTests.aSystemIsAskedForOnceTheGraphShowsItAndAgainOnlyOnceAChangeRests -->
- A curve's points, and those where it meets another, go as soon as its height
  changes. Those of a curve that is of an approximate answer are all marked
  approximate, and have no exact form looked for. No other curve uses one: a
  line that uses a name whose answer is approximate is refused, though the
  engine gives no line that defines a name such an answer.
  <!-- test: GraphTests.aCurvesPointsGoAsSoonAsItsHeightChangesAndTheOthersStay -->
  <!-- test: GraphTests.thePointsOfACurveWithAnApproximateValueAreApproximate -->
  <!-- test: WorksheetTests.aNameWithAnApproximateAnswerCannotBeUsedAndItsOwnCurveIsApproximate -->
- Each place marked has one dot: a square on its corner where two curves meet,
  otherwise a disc for a root and a ring for a point that turns. Points are at
  one place when both their coordinates are exact and equal. Two that only look
  the same, or that are not written the same way, as √8 and 2√2, are two places:
  they share a dot where they are drawn at one spot, and taps go round them. A
  dot that would run into another is left out, unless its place is selected.
  <!-- test: GraphTests.whatADotIsIsToldWithoutItsColour -->
  <!-- test: GraphTests.aRootOfTwoCurvesThatIsAMinimumAndWhereTheyMeetIsOnePlace -->
  <!-- test: GraphTests.pointsWhoseDecimalsOnlyLookTheSameAreTwoPlacesWithOneDotThatTapsGoRound -->
  <!-- test: GraphTests.aDotThatWouldRunIntoAnotherIsLeftOutUnlessItIsSelected -->
- A tap within 22 points of a dot shows the place's label: all that is marked
  there, curve by curve where there are two or more, and its coordinates once.
  They are shown as an answer is, and a tap on the label turns both to their next
  forms, as √2 to ≈ 1.414213562. A height that is not known is left out. A tap
  elsewhere closes the label, and one on another dot moves it.
  `make test-ui-graph` shows and closes one by touch, in a simulator.
  <!-- test: GraphTests.aTapWithin22PointsOfADotSelectsItAndOneElsewhereSelectsNone -->
  <!-- test: AppUITests.aTurnShowsTheDecimalAndTheNextTheExactFormAgain -->
  <!-- test: AppUITests.aCoordinateFoundAsADecimalIsAlwaysApproximate -->
  <!-- test: AppUITests.aPlaceOnTwoCurvesSaysWhatItIsOfEach -->
- The label is in the graph, never over its dot, and over as few other dots as can
  be. Where it would be over its own or another it is lower, as wherever it is too
  tall for the graph: Add to worksheet is then a plus beside the coordinates, in
  place of a row of its own. Where it would be over its own even so, it has the room
  above that, beneath it or at one side, and scrolls there. It leaves an edge of the
  graph clear, to tap to close it, and scrolls when it is too large for the rest. It
  stays the same one when its point is shown to be at another's place.
  <!-- test: GraphTests.theCardOfAMarkedPointIsNeverOnIt -->
  <!-- test: GraphTests.theCardOfAMarkedPointIsLowerWhereThatHidesNoOther -->
  <!-- test: GraphTests.theCardOfAMarkedPointDoesNotScrollToSpareAnother -->
  <!-- test: GraphTests.itIsWhereItHidesTheFewestOtherPoints -->
  <!-- test: GraphTests.oneThatWouldFillTheViewLeavesAnEdgeOfItClear -->
  <!-- test: GraphTests.placesShownLaterToBeOneJoinAndTheOneSelectedStaysSelected -->
- A trace whose point comes within 6 points of a dot on its curve shows that
  label in place of what is said of the trace, until it is past the dot. Lifted
  there, the label stays. A finger that moves from one side of a dot to the other
  in one step goes over it. If the dot goes while the trace is on it, the height
  there is asked for.
  <!-- test: GraphTests.aTraceBroughtToADotOfItsCurveSelectsItAndPastItGoesOn -->
  <!-- test: GraphTests.alongSinXMostNumbersAreReadAndEachDotIsStillStoppedAt -->
  <!-- test: GraphTests.aTraceWhoseDotGoesIsAskedAboutWhereItIs -->
  <!-- test: GraphTests.aTraceOnAMeetingIsAskedAboutWhenTheOtherCurveChanges -->
- VoiceOver has an element for each place, which reads what is there and where
  along the axis, and a double tap on it shows the label. The label reads all
  that it shows, and its escape gesture closes it.
  <!-- test: GraphTests.voiceOverReadsWhatADotIsAndWhereAlongTheAxis -->
- VoiceOver reads the graph as its window and how many curves it draws, then its
  places from left to right, then its curves.
  <!-- test: GraphTests.voiceOverReadsTheDotsFromLeftToRightWhicheverIsSelected -->
  <!-- test: PlottingTests.aWindowIsReadToAHundredthOfItsSpan -->
  <!-- test: GraphTests.aCurveThatCannotBeSampledIsNotDrawnAndSaysWhyUntilItCan -->

## Editor

- STIX Two Math 2.13 b171 is bundled with its licence. Its MATH table is
  read once into the constants layout takes, and its glyphs' advances and
  ink, the mathematical italic forms for the letters of names, into the
  metrics value, which holds every glyph layout sets.
  <!-- test: EditorTests.theFontIsTheReleaseCommitted -->
  <!-- test: EditorTests.everyConstantIsTheFontsOwn -->
  <!-- test: EditorTests.everyGlyphTheLayoutSetsIsInTheTables -->
  <!-- test: EditorTests.anItalicLetterIsTheMathematicalItalicGlyph -->
- An expression is drawn from its layout: glyphs on their baselines,
  fraction and radical rules, radical signs, brackets and bars stretched to
  what they hold, big operators in their display form, and the boxes of
  empty slots, all inside the view's frame. The caret is drawn at its
  place, a tap gives the place nearest it, and if the font cannot be
  loaded the view says so in words.
  <!-- test: EditorTests.aTapAtACaretGivesItsPlace -->
  <!-- test: EditorTests.theFontIsFoundInTheBuiltBundle -->
  <!-- test: EditorTests.aBigOperatorIsItsDisplayForm -->
  <!-- test: EditorTests.eachDrawingsInkIsInsideItsFrame -->
  <!-- test: EditorTests.eachViewRenders -->
- VoiceOver reads the expression as one element whose value is its spoken
  form, as "1 plus 2 over 3", with the part that does not read, if one is marked.
  <!-- test: EditorTests.thePartThatDoesNotReadIsSpokenOrWhereItIsIfNothingIsThere -->
- A selection is drawn as a tinted amber frame behind its nodes, or around
  its slot's box when it is an empty slot.
  <!-- test: EditorTests.aSelectionIsDrawnAroundItsNodes -->

## Keypad

- The keys, the tab each shows under, their places in both arrangements, and
  their actions are one table, with no two keys in one cell. The matrix key inserts a 2×2
  of empty cells. The eˣ key inserts a power of the constant e with an empty
  exponent, or makes the selection its exponent.
  <!-- test: KeypadTests.noTwoKeysShareACell -->
  <!-- test: KeypadTests.theMatrixKeyInsertsATwoByTwoOfEmptyCells -->
  <!-- test: ExpressionCoreTests.eachRowOfTheTableGivesItsTreeAndCursor -->
- Every kind of atom and of template has a key, as have the constants π, e,
  i and ∞, each Latin letter and θ in both cases, and each of the 22 functions the
  engine's bridge names but exp, which eˣ types. A test fails when one of them has
  none.
  <!-- test: KeypadTests.everyAtomHasAKey -->
  <!-- test: KeypadTests.everyTemplateHasAKey -->
  <!-- test: KeypadTests.everyConstantTheEngineTakesHasAKey -->
  <!-- test: KeypadTests.everyLatinLetterHasAKeyAndOfTheGreekOnlyTheta -->
  <!-- test: KeypadTests.everyFunctionTheEngineTakesHasAKey -->
- The keypad has five tabs, Basic, Calc, Trig, More and abc, and opens on the
  first. The digits and what is beside them, four rows of six, are the same
  under every tab but abc, and twelve more cells change. The letters take the place of the digits too, but keep the last row, and backspace and
  next-slot where the digits have them.
  <!-- test: KeypadTests.theLowerFourRowsAreTheSameUnderEveryTabButTheLetters -->
  <!-- test: KeypadTests.eachTabHasItsOwnTwelveCellsInOneOrder -->
  <!-- test: KeypadTests.theLettersRunAcrossTheKeypadInOrder -->
- The twelve cells are two rows above the digits, or, on a keypad at least 580
  points across, four rows of three beside them, read in the same order. The
  keypad is then four rows high, with keys at least 44 points either way on
  iPhone Duo opened upright, and all of it is below the fold there.
  <!-- test: KeypadTests.theArrangementGoesByTheWidthAndLeavesEveryKeyWideEnough -->
  <!-- test: KeypadTests.theTabsKeysAreDrawnLeftOfTheDigitsAndBothTypeInOneLine -->
  <!-- test: AppUITests.openedUprightTheKeypadIsBelowTheFoldWithKeysTallEnough -->
  <!-- test: AppUITests.theKeypadTakesItsShareWhereItHasSixRowsAndNoMoreThanItNeedsWhereItHasFour -->
- The keypad is as tall as its rows of keys and the space around each, and the
  lines have the rest of the height. The graph, where it has the keypad's
  place, has the same, and no tab is amber while it does, as no key is shown. Beneath
  a bar across the top the lines fade out over 12 points where there are more above,
  and a line that is scrolled to is whole beneath that. Both are seen in pictures and
  held by no test.
  <!-- test: KeypadTests.theKeypadsHeightIsThatOfItsKeys -->
- A key takes a touch to halfway across the space around it, so one between two keys
  is always on one of them. On the lowest screen, an iPhone SE's, a key is drawn 38.3
  points tall and takes a touch 44.3 points tall, and the lines have 238 points. The
  buttons of the bar are the system's: in one across the top they are drawn 36 points
  tall and take a touch 44 points tall. `make test-ui-ordinary` touches a key and a button
  beside where they are drawn.
  <!-- test: AppUITests.onTheLowestScreenAKeyTakesATouchOfOver44PointsAndTheSignsAreAsLarge -->
- A tab stays until another is chosen, whatever is typed, and a shift among
  the letters holds for one capital. Choosing a tab keeps the line, its cursor
  and its selection, so a function can be put around it.
  <!-- test: KeypadTests.theKeypadOpensOnBasicAndTheTabStaysWhateverIsPressed -->
  <!-- test: KeypadTests.shiftHoldsForOneLetter -->
  <!-- test: AppUITests.choosingATabKeepsTheLineAndItsSelection -->
- On the tab Calc, the key `f(x)` types that, with the caret after it, at any
  place in a line and in what goes in place of a name, as its four parts typed
  one by one would and as one step to undo. Over a selection it puts f and
  brackets around it. It always says f, whatever the section defines, and is
  never dimmed. The key is one cell wide. The last two of More's twelve cells have
  no key, and every key one cell wide is where Basic's is in the same cell and as large.
  <!-- test: AppUITests.aFunctionIsDefinedByItsKeyAndCalledOnTheNextLine -->
  <!-- test: AppUITests.itTypesWhatItShowsAnywhereInALineInOneStep -->
  <!-- test: AppUITests.overASelectionItPutsFAroundItInOneStep -->
  <!-- test: AppUITests.itAlwaysTypesFAndIsNeverDim -->
  <!-- test: ExpressionCoreTests.eachRowOfTheTableGivesItsTreeAndCursor -->
  <!-- test: KeypadTests.theOnlyEmptyCellsAreAtTheEndOfMore -->
  <!-- test: KeypadTests.aCellWithNoKeyMovesNoOtherKey -->
- `f(x)` shows a small g and h at its top, and a press held on it offers
  `g(x)` and `h(x)` as one held on `=` offers `<`. VoiceOver calls the key "f of
  x", and has the actions "g of x" and "h of x" on it. `make test-ui` types
  `f(x) = x²` and `f(3)`, which is 9, and `g(x)` and `h(x)` by a held press.
  <!-- test: KeypadTests.theKeyForFOffersGAndHAndEachTypesWhatItSays -->
  <!-- test: KeypadTests.fHasAnActionForGAndHByItsNameAndAPressTypesF -->
- `eˣ` shows a small e at its top, and a press held on it offers the constant e
  in the same way, which has no other key. VoiceOver has the action "the constant e"
  on it. `ln` is beside it on Basic, and `exp` has no key: a saved line that has it
  opens, reads and is asked of the engine as it was. `make test-ui` types three
  powers of e by three quick presses, e by a held one, and ln.
  <!-- test: KeypadTests.theKeyForAPowerOfEOffersEAndLnIsBesideIt -->
  <!-- test: KeypadTests.aPowerOfEHasAnActionForEByItsNameAndAPressTypesThePower -->
  <!-- test: AppUITests.eachTypesWhatItShowsAnywhereInALineInOneStep -->
  <!-- test: AppUITests.lnAndThePowerOfETakeTheSelection -->
  <!-- test: AppUITests.aSavedLineWithExpOpensAsItWas -->
- An answer has a power of e as that key types it, `e²`, and `(eˣ)²` with brackets where a
  power is taken of one, wherever it stands: in a sum, a quotient, an exponent, a root, a
  function, a matrix, a solution, where an answer holds, a point of the graph or a worked
  example. VoiceOver reads it as it reads a typed one. The engine still gives it as
  `exp( )`, which is what is saved, asked, and put in place of a name below, so a saved
  answer is drawn so with nothing asked again. A line typed or saved with `exp( )` stays as
  it was typed. e² as a line of its own is as simple as it can be, so it shows its decimal,
  and eˣ the mark of a line given back as it was.
  <!-- test: ExpressionCoreTests.aPowerOfEIsWrittenAsItsKeyTypesItInEachPlace -->
  <!-- test: ExpressionCoreTests.whatIsDrawnReadsBackAsTheStructureItWasWrittenFrom -->
  <!-- test: ExpressionCoreTests.aStructureAtItsBoundsIsWorkedOnASmallStackAndIsNeverRefusedForIt -->
  <!-- test: WorksheetTests.theAnswerAndWhereItHoldsHaveItAsItIsTyped -->
  <!-- test: WorksheetTests.solutionsHaveItWhetherTheyAreListedOrRounded -->
  <!-- test: WorksheetTests.anAnswerOfThePowerThatWasTypedRepeatsTheLine -->
  <!-- test: WorksheetTests.itIsSavedAndStoodForAsTheEngineGaveIt -->
  <!-- test: WorksheetTests.aPointOfTheGraphHasItAsItIsTyped -->
  <!-- test: WorksheetTests.everyExampleOfTheTableIsShownWithItsInputAndItsResult -->
- Typed key by key, `a := 5`, eˣ, 5!, the sum of 1/k² from 1 to ∞, the limit
  of 1/x at ∞ and at 0 from the right, and asin(½) read as they say. Two
  letters one after the other are two names, and read as their product.
  <!-- test: AppUITests.aLineTypedKeyByKeyReadsAsWhatItSays -->
- The keypad view draws the keys of the tab it is given from the table alone:
  every key once, where the table places it, but for those a held key offers,
  each row covering its six or nine columns. Its keys grow with the space it is
  given; a press sends the key's action, and each key's accessibility label is
  its name in the table, which no key that does something else shares. The
  definite integral's key has its limits, so it is told from the integral's.
  <!-- test: KeypadTests.everyKeyIsDrawnInOneCell -->
  <!-- test: KeypadTests.eachRowCoversItsColumnsWithNoGapOrOverlap -->
  <!-- test: KeypadTests.aPressSendsTheKeysAction -->
  <!-- test: KeypadTests.keysThatShareALabelAreToldApartWhenDrawn -->
  <!-- test: KeypadTests.noTwoKeysThatTypeDifferentThingsShareAName -->
- A key that types a letter shows it as the worksheet draws a name, in its
  mathematical italic form in STIX Two Math, and one that types a constant
  shows it upright in the same font, so the letters e and i are told from
  the constants. No other key is drawn so: the times key keeps an upright
  `×`. A letter and a constant grow with the reader's text size as the digits do. The
  functions' names grow by how many letters they have, up to three, four, or more: all
  of as many are of one size, the largest they have room for, and none is more than a
  quarter larger than those a letter longer, as sin is beside asin. A long name on a key
  of two columns is as large as the short ones.
  <!-- test: KeypadTests.eachNameIsAsLargeAsOneOfAsManyLettersAndNoMoreThanAQuarterLargerThanTheNext -->
  <!-- test: KeypadTests.eachIsNoLargerThanItsKeyHasRoomFor -->
  <!-- test: KeypadTests.aLongNameOnAKeyOfTwoColumnsIsAsTheShortOnes -->
  <!-- test: KeypadTests.noNameIsLargerThanTheTextNorSmallerThanAtTheUsualSize -->
  <!-- test: KeypadTests.onlyTheKeysThatTypeANameAConstantOrAFunctionAreLettersAndTimesIsNotOne -->
  <!-- test: KeypadTests.eachTabsLettersAreDrawnByTheCallerItalicForANameAndUprightForAConstant -->
  <!-- test: EditorTests.aLettersFormIsTheWorksheetsItalicGlyphAndTimesStaysUpright -->
- A key that types a template shows it as the maths layout sets it on an empty
  line, with a box of one size for every slot: `x` with a raised box, or a sum
  with its limits. So does the key `f(x)`, and each that it offers. What follows the sign of an integral, a sum, a product, a
  limit or a derivative is left out, at every size. A function's key has its
  name, upright as the worksheet draws it, and the brackets' keys are `(` and
  `)`.
  <!-- test: KeypadTests.everyTemplatesKeyHasItsTemplateButAFunctionsAndTheBrackets -->
  <!-- test: KeypadTests.eachTabsTemplatesAreDrawnByTheCaller -->
  <!-- test: AppUITests.everyTemplatesKeyIsDrawnByTheMathsLayoutAtOneSizeAndFitsIt -->
  <!-- test: AppUITests.aTemplateIsToldFromTheOthersWithoutItsBodyAtEverySize -->
- A key is as light as what it does: the digits and the point the lightest,
  what else types between, and what turns the keypad, moves the caret or
  takes back what was typed the darkest, but for `)`, which is as light as
  `(`. `EXE` is amber. What is written on a key that is not dimmed has a
  contrast with it of at least 4.5 to 1.
  <!-- test: KeypadTests.eachKeyHasTheToneOfWhatItDoes -->
  <!-- test: KeypadTests.whatIsWrittenOnAKeyCanBeRead -->
  <!-- test: KeypadTests.eachToneIsLighterThanTheNextAndAllThanTheGround -->
- Words and maths have a contrast of at least 4.5 to 1 with what they are drawn
  on, translucent colours laid over it: a line's sentence, an answer dimmed while
  a slider moves, a tool and why there is none, the numbers on the graph. A
  curve, its axes and its frame have at least 3 to 1, a curve on another's region
  too. Three things have less: a region's shade, which is as strong as leaves the
  curves on it readable, but for Increase Contrast, a key that is dimmed, and the rules and the grid.
  <!-- test: AppUITests.wordsCanBeRead -->
  <!-- test: AppUITests.marksCanBeSeen -->
- With Increase Contrast what is grey is lighter, each key but `EXE` and the
  edited line's card have an edge, and the rules, the grid, the axes, a dimmed key
  and the mark of a curve that is not drawn are stronger. A region has thin
  slanting lines across it, at least 3 to 1 with the ground, which stay where they
  are on the graph as it is dragged and zoomed, and its mark has them too. All is as it was without it.
  <!-- test: GraphTests.theLinesStayWhereTheyAreOnTheGraphAsItIsMovedAndZoomed -->
  <!-- test: GraphTests.theLinesAreAsFarApartAtAnyZoom -->
  <!-- test: AppUITests.whatIsQuietIsStrongerWithIncreaseContrast -->
- `=` shows `<>≤≥` small at its top, on a ground of their own, as each key that offers
  others while it is held shows those. They are 13 points at the usual text size and
  grow with the text as far as leaves half the key to its own label, which is to 15 on an
  iPhone SE. Over `f(x)` and `eˣ`, whose labels would get smaller for that, they grow to
  18 on a key 53 points tall, and on an iPhone SE do not. A quick press types `=`. A finger held
  on it for 0.3 s is shown a row of those four over the key, the one it is on
  in amber, and the one it lifts from is typed: a finger that has not left `=`
  types `=`, and one that lifts beside the row and the key types nothing.
  VoiceOver has an action on `=` for each sign, by its name, as "is less than
  or equal to"; what it says has not been heard on a phone.
  <!-- test: KeypadTests.equalsOffersEachInequalitysKeyAndItTypesTheSignItsNameSays -->
  <!-- test: KeypadTests.equalsHasAnActionForEachInequalityByItsNameAndAPressTypesEquals -->
  <!-- test: KeypadTests.theRowIsOverTheKeyAndWithinTheKeypad -->
  <!-- test: KeypadTests.aFingerIsOnWhatIsUnderItAndAPressIsOnTheKeyUntilItLeaves -->
- The degree key marks the number before the cursor.
  <!-- test: KeypadTests.theDegreeKeyMarksTheNumberBeforeTheCursor -->
- No file of the Keypad module but the table writes a key's text.
  <!-- gate: scripts/check_one_key_table.sh -->
- A key whose action the caller cannot carry out yet is drawn dimmed and
  sends nothing.
  <!-- test: KeypadTests.aDisabledKeySendsNothing -->

## App

- The app opens, the first time, on a worksheet of one empty line above
  the keypad. Its lines scroll, each with its expression on the left and its answer on the
  right. A tap on a line makes it the one the keypad edits, with the caret
  where it was tapped, and keys edit it and move its cursor through the
  expression's edits and moves. `EXE` moves to the line after, and on the
  last line starts a new one, unless that line is empty. A change to a line
  is worked out down the lines that use it: with `x := 2`, `y := x + 1` and
  `y × 2`, editing the first to `x := 5` makes the third 12. `ans` is dimmed
  until there is a result to recall. The lines' size is a fourteenth of the
  width, from 22 points to the 27 a closed iPhone Duo gives, so opening the
  phone does not make the maths larger. It grows with the reader's text size, as
  far as the system scales a title and not in steps, which `make test-ui`
  measures from the usual size to the largest without the accessibility sizes.
  <!-- test: AppUITests.oneThenPlusThenAFractionOfTwoOverThreeIsTyped -->
  <!-- test: AppUITests.theCloseBracketsKeyLeavesTheBrackets -->
  <!-- test: AppUITests.backspaceAtTheStartDoesNothing -->
  <!-- test: AppUITests.answerIsNotCarriedOutYet -->
  <!-- test: AppUITests.aTapAtACaretPutsTheCursorAtItsPlace -->
  <!-- test: AppUITests.theLinesSizeFollowsTheWidthBetweenItsBounds -->
  <!-- test: AppUITests.threeLinesTheFirstEditedAndTheThirdsResultChanges -->
  <!-- test: AppUITests.aTapOnALineMakesItTheOneTheKeypadEditsWithTheCaretWhereItWasTapped -->
  <!-- test: AppUITests.aLineOpenedForEditingHasItsCaretWhereItWasTappedOrAtItsEnd -->
  <!-- test: AppUITests.executeMovesToTheLineAfterAndOnTheLastStartsOneButNotFromAnEmptyLine -->
- Lines are taken away in four ways, each one step to undo. A press held on
  backspace for half a second empties what the keypad edits, once, however long
  it is held, and presses one after another never do. Backspace on an empty
  line, or a hold on it, removes the line, and the keypad goes to the end of the
  line before it, or from the first line to the start of the next. Delete,
  beside the line while the whole of it is selected, removes it. Clear
  worksheet, in the toolbar's menu, asks first, saying how many lines go; the
  cleared worksheet is saved as any change is, and undo, while the app is open,
  gives back the lines and saves them. VoiceOver has an action on each line that
  deletes it, and one on backspace that empties the line.
  The line a clear leaves is on screen with its caret, and what is typed on it is
  seen, however long the worksheet was. A change that leaves fewer lines, and none
  from the first that was drawn on, has the rows of the list made again: a clear, a
  redo of one, or a section folded away with only lines above it left. SwiftUI could
  otherwise draw none of them, whatever was typed. An undo of a clear shows the whole
  of the edited line, and left lists of 11, 20 and 35 lines 6, 11 and 5 points short of
  their end, which is room beneath the last line. `make test-ui` opens a worksheet
  longer than the screen, clears it and types. It looks for nothing on screen before
  that, as to look has the rows made, and then the line was drawn.
  <!-- test: AppUITests.aHoldOnBackspaceEmptiesTheLineInOneStepAndLeavesIt -->
  <!-- test: AppUITests.aHoldOnAnEmptyLineRemovesItAsATapDoes -->
  <!-- test: AppUITests.backspaceOnAnEmptyLineRemovesItAndTheCaretIsAtTheEndOfTheLineBefore -->
  <!-- test: AppUITests.backspaceOnTheFirstLineGoesToTheStartOfTheNextAndOnTheOnlyOneDoesNothing -->
  <!-- test: AppUITests.deleteIsOfferedOnAWholeLineAndRemovesIt -->
  <!-- test: AppUITests.aLineThatIsNotEditedIsDeletedAndTheKeypadStaysWhereItWas -->
  <!-- test: AppUITests.theOnlyLineUnderADividerTakesItAndTheKeypadGoesAbove -->
  <!-- test: AppUITests.inPlaceOfANameAHoldEmptiesWhatIsTypedAndNoLineGoes -->
  <!-- test: AppUITests.theWorksheetClearedIsSavedAsOneEmptyLineAndAnUndoSavesItAsItWas -->
  <!-- test: AppUITests.theListIsMadeAgainOnceNoRowIsLeftFromTheFirstDrawnOn -->
  <!-- test: AppUITests.theMenusLabelIsNoTabs -->
  <!-- test: KeypadTests.aHoldIsNoPressAsTheFingerLiftsAndTheNextTouchIsAPress -->
- A worksheet with nothing in it says "Type a sum, or an equation to solve." over
  its one line, in the size and grey of what is said beside a line, with Help, a
  button that opens it, at the end of that row, or beneath the words where they do
  not fit on one. Both go at the first key and come back with an empty worksheet, by
  backspace, an undo or a clear, and no line moves, as the lines are at the foot of
  their list. VoiceOver reads the line first. They are not there while the graph has
  the keypad's place. `make test-ui` opens Help from there, types a key and takes it
  back.
  <!-- test: AppUITests.anEmptyWorksheetSaysWhatCanBeTypedAndTheFirstKeyTakesThatAwayAndMovesNoLine -->
  <!-- test: AppUITests.itIsSaidOnlyWithNothingElseInTheWorksheetAndTheKeypadThere -->
  <!-- test: AppUITests.voiceOverReadsItAfterTheLineAndHelpIsAButtonAfterIt -->
- Where a line and its answer do not fit side by side, the answer is on the
  right of the row beneath. A sentence in place of an answer is beside its line
  while that leaves it half the row, and a width that grows with the reader's text
  size, so in the largest text most are beneath. All that is said beside or beneath
  a line is in one size, and each of its rows ends at the right, where an answer does:
  why it has no answer, a remark on one, where one holds, and why it has no curve.
  A line or an answer wider than its row scrolls
  sideways inside it, fades out at each edge it runs past, and leaves a drag
  up or down to scroll the lines. So does the expression of a worked example, and what
  an operation put in place of a name. A line keeps its caret in sight as it is
  typed.
  <!-- test: AppUITests.anAnswerIsBesideItsLineOnlyWhereBothFit -->
  <!-- test: AppUITests.theTwoTakeOneRowOrTwo -->
  <!-- test: AppUITests.eachRowOfASentenceEndsAtTheRight -->
  <!-- test: AppUITests.aSentenceInPlaceOfAnAnswerAndOneBeneathItAreSetTheSameWay -->
  <!-- test: AppUITests.whatIsTooWideFadesAtEachEdgeItRunsPast -->
- Solutions, or the eigenvalues of a matrix, that do not all fit on one row are
  each on a row of their own, all from one place, so each `x =` is under the last.
  One too wide by itself scrolls sideways. Above them is how many there are, as
  "7 solutions", since the last can be out of sight: "3 values" of eigenvalues,
  "2 families of solutions" where each stands for many, and "listed" after it where
  the answer says that there are others. The numbers an equation leaves out are
  still one sentence, with its commas, "and" and full stop. VoiceOver reads all of
  them as it does on one row, and a tap turns all of them. A row with its solutions
  taller than the lines' space is shown from its top, so its line and how many
  solutions there are stay in view. Where the edited line is above them and in view,
  with the list at its end, it stays in view as they come. `make test-ui` solves
  x² = 2 at the largest text size and turns it, x⁷ = 2 at the usual size, and
  x⁷ = n as n is given its value above it.
  <!-- test: AppUITests.solutionsThatFitAreOnOneRowAndOthersEachOnTheirOwn -->
  <!-- test: AppUITests.aRowThatHasTheWidthItAskedForFits -->
  <!-- test: AppUITests.solutionsThatAreRoundedAndTheNumbersLeftOutAreOnRowsToo -->
  <!-- test: AppUITests.aListOnRowsSaysHowManyItHolds -->
  <!-- test: AppUITests.aRowTallerThanTheListIsShownFromItsTop -->
- What gives several unknowns is on one row, as `x = 1, y = 2`, and never on two. Another
  solution is on a row of its own, with "or" before it and how many there are above, and
  one with i in it is after those without. Solutions of one unknown, and stretches of its
  values, as `1 < x ≤ 3`, are on one row with "or" between them where they fit. A row too
  wide scrolls sideways.
  <!-- test: AppUITests.whatOneSolutionGivesIsOnOneRow -->
  <!-- test: AppUITests.solutionsOnRowsAreCounted -->
  <!-- test: AppUITests.everyAnswerIsDrawnInTheWidthOfANarrowPhone -->
  <!-- test: AppUITests.anAnswerGivenTheRoomItAskedForIsDrawnAsItAsked -->
  <!-- test: WorksheetTests.realSolutionsAreBeforeTheRest -->
- An answer of several cases shows the usual one: the only one that asks no more of the
  letters than ≠, <, >, ≤ or ≥. Beneath it, in grey, is where it holds, as "where a ≠ 0",
  and beside that a button, "Other cases", which opens the others beneath and closes them.
  It takes a touch 44 points tall and wide, changes no line, makes no step to undo and is
  not saved. The answer is then on a row beneath its line, which stays where it is. Where
  no case is the usual one, or two are, all are shown. "Other cases are not given." is last
  among the others, or in place of the button where there is none to open. In Variables,
  whose rows are buttons, "There are other cases." is in its place. `make test-ui` opens the
  other cases, closes them, and turns the answer at the largest text size.
  <!-- test: WorksheetTests.theUsualCaseIsShownAndTheOthersCanBe -->
  <!-- test: WorksheetTests.theOtherCasesAreOpenUntilTheyAreClosedOrTheLineChanges -->
  <!-- test: AppUITests.theButtonOpensTheOtherCasesAndClosesThemAndNothingElseChanges -->
  <!-- test: AppUITests.theButtonTakesATouchFortyFourPointsTall -->
  <!-- test: AppUITests.whereACaseHoldsIsQuiet -->
  <!-- test: AppUITests.whatIsAlwaysBeneathItsLineIsNotBesideItWhereItFits -->
  <!-- test: AppUITests.theLineStaysWhereItIsAsItsOtherCasesOpen -->
- A number an answer leaves free is written t, s, r and then other letters, and any whole
  number in such an answer k, m, n and then others, but never as a letter that a line of
  the worksheet has. Beneath the solutions is what each is, as "Here t is any number.", or
  beside one what it is held to, as "for t ≤ 3".
  <!-- test: WorksheetTests.theLettersForItsNumbersAreInUseNowhere -->
  <!-- test: WorksheetTests.freeAndWholeNumbersHaveLettersOfTheirOwn -->
- A tap turns every number of such an answer to its decimal, in all its cases, and the next
  turns them back. They are asked for in one request, and kept in the saved worksheet. What
  has a letter in it, or a number left free, stays as it is, and so does where a case holds.
  <!-- test: EngineInterfaceTests.everyNumberIsAskedForOnceAndTurnsWhereverItStands -->
  <!-- test: EngineInterfaceTests.eachCaseHasTheDecimalsOfItsOwnAndWhereItHoldsIsAsItWas -->
  <!-- test: EngineInterfaceTests.nothingIsAskedOrTakenWhereThereIsNone -->
  <!-- test: AppUITests.aTapTurnsEveryCaseToItsDecimalsAndTheNextTurnsThemBack -->
- VoiceOver reads each case whole, where it holds first: "Where k equals 2. x equals 1 minus
  t, y equals t. Here t is any number." It has "Other cases" as a button, which says whether
  they are shown. As an answer comes the case that is shown is read, and that there are others.
  <!-- test: AppUITests.eachAnswerIsReadWholeWithWhereItHoldsFirst -->
  <!-- test: AppUITests.anAnswerThatIsNotAllThereIsSaysSo -->
  <!-- test: AppUITests.eachRoundedNumberIsReadAsOne -->
- The line being edited is in a card, a little lighter than the ground, with
  its caption, its curve's mark and its answer, which is amber. Every other
  answer is white, and a sentence in place of an answer, a remark and the check
  mark are grey. A sentence that is what is so in one case of an answer is white. The maths that says
  where an answer holds is amber on every line, and its words are grey; of one case of several both are grey.
  A thin rule is between one line and the next in a section, and
  not at the card. A row is as tall, and its maths in the same place, in the
  card as out of it.
  <!-- test: AppUITests.aRuleIsBetweenLinesOfASectionAndNotAtTheCard -->
  <!-- test: AppUITests.nothingInARowMovesAsItIsEdited -->
  <!-- test: AppUITests.onlyTheEditedLinesAnswerIsAmber -->
- The edited line is brought into view again as its answer comes and its row
  gets another height, and as that of a line above it comes and moves it, unless
  the lines were scrolled by hand since, or sent to another line by a tap on a name
  in Variables or by a point of the graph that is added to them. It is done at once
  and through the list itself, so nothing is left that could undo a drag that begins
  just after.
  Lines are scrolled by hand from when a finger begins to drag them, and as they
  go on after it lifts. The first whole row on screen of lines scrolled by hand
  stays where it is, to within a point and as far as the list goes, as each answer
  comes, as a line shows that it is still being worked out, as a finger rests
  on a slider or lifts from it, as VoiceOver adjusts a slider, as a slider's range
  moves its value, and as what a plot says under its line comes or goes. Lines left
  at the end of the list stay at its end.
  What is said of a failed save comes above the list, which is as much shorter
  while it shows. As it comes and as it goes every line stays where it is on
  screen, to within a point and as far as the list goes, whether or not the lines
  were scrolled by hand, so lines at the end of the list are at its end still and
  the sentence covers the lines that were at the top. The edited line is then
  brought into view again, as for an answer, unless the lines were scrolled by
  hand. The list is laid out and put there before anything is drawn.
  A row is put back only once SwiftUI is done with whatever asked for the change,
  as until then the list is not told where its rows are. So the end of a slide,
  VoiceOver's adjustment and a range that was typed are taken in a moment after
  they are asked for, and a line says of its curve what the graph said a moment
  before.
  What is waiting to be drawn as a drag begins is laid out before the drag moves a
  line: with the list at its end, where it rested there as the answers came, and
  otherwise with the first row on screen in its place.
  A drag moves the lines as far as the finger has moved since it went down, less
  the 10 points before the system takes it for a drag, as far as the list goes:
  also where the app was busy and is told of the drag late, or only once it is
  over. Told so late, the system's list knows only where the finger was first and
  last, and can have the lines go on after a finger that had come to rest. A row
  taller than the list is shown from its top, or where its caret is.
  `make test-ui-graph` drags the lines by touch while the app is held up for the
  whole of the drag, and then has every answer change. It also has a row above the
  first one on screen change height by a plot's sentence and by a range that moves
  a slider's value. `make test-ui` has a save fail and then succeed, with the lines
  dragged down and with them at their end, and has the sentence come where the
  edited line is. No test has an answer come
  in the same moment as a drag the app was told of late: that was counted by hand,
  with the answers and the app held back on purpose. VoiceOver's adjustment is
  made by the slider's own action, and has not been made by VoiceOver itself.
  <!-- test: AppUITests.aRowOfAnotherHeightIsShownAgainUnlessTheLinesWereScrolledByHand -->
  <!-- test: AppUITests.whoeverAskedLastWhereTheLinesAreToBeHasThemThere -->
  <!-- test: AppUITests.aRowIsShownAgainByAsLittleAsShowsAllOfItAndFromItsTopWhereItIsTheTaller -->
  <!-- test: AppUITests.theEditedLineStaysInViewAsLinesAboveItGrow -->
  <!-- test: AppUITests.theLinesAreScrolledByHandAsAFingerMovesThemAndAsTheyGoOnAfterItAndNotByTheApp -->
  <!-- test: AppUITests.aDragMovesTheLinesAsFarAsTheFingerMovedBeforeTheAppWasToldOfIt -->
  <!-- test: AppUITests.theFirstRowThatBeginsOnScreenIsTheOneThatStays -->
  <!-- test: AppUITests.theSameRowStaysAtTheSamePlaceForEveryAnswer -->
  <!-- test: AppUITests.anotherRowStaysOnceTheOneThatDidIsMovedOrGone -->
  <!-- test: AppUITests.aRowUnderHalfAPixelAboveTheTopIsDrawnWhole -->
  <!-- test: AppUITests.whatALineShowsUntilItsAnswerComesIsTakenInAsTheAnswerIs -->
  <!-- test: AppUITests.theSlidersLineShowsItsAnswerAgainAsAnAnswerIsTakenIn -->
  <!-- test: AppUITests.voiceOversAdjustmentOfASliderIsTakenInOnceItsActionIsOver -->
  <!-- test: AppUITests.aRangeThatMovesTheSlidersValueIsTakenInAsAnAnswerIs -->
  <!-- test: AppUITests.whatTheGraphSaysOfALineIsTakenInAsAnAnswerIsOnceTheChangeThatHadItSaidIsOver -->
  <!-- test: AppUITests.whatIsSaidOfSavingIsTakenInAsItComesAsItChangesAndAsItGoes -->
  <!-- test: AppUITests.aListWhoseTopAloneMovedShowsTheEditedLineUnlessTheLinesWereScrolledByHand -->
  <!-- test: AppUITests.theRowsOnScreenStayAsTheRowsAboveGetShorterOrTaller -->
  <!-- test: AppUITests.theListGoesNoFurtherThanItsEnds -->
  <!-- test: AppUITests.aRowTallerThanTheListIsShownFromItsTop -->
- While a divider's title is typed on the system's keyboard the keypad and the
  tools for a line are not drawn, and the lines have the keypad's room; few
  lines stay where they are and leave it empty beneath them. The two come back
  as that keyboard goes, on its return key or a tap on a line, and the lines
  stay where they are until a key, a slider or a tap on a line shows the edited
  one. A tap on one of the keypad's tabs ends the title too, as do Graph, in the
  bar or its menu, and a line dropped on it or on the graph: the title is kept as
  it was typed, that keyboard goes, and the graph and the keypad have the room
  they have at any other time. `make test-ui` chooses Graph from the menu.
  Lines at the end of their list stay there in every frame as the keypad comes back.
  With the graph in the keypad's place it stays as it is, with its foot beneath the
  system's keyboard, and so do the lines above it. `make test-ui` types the first
  title and the last of a worksheet of four lines both ways, and reads where each is
  before, as it is typed and after Return.
  Two things do move: a title less than 20 points from the top of the list
  goes down to 20, and opened upright, where the system's keyboard is taller
  than the keypad, lines at the foot of the list are higher by the difference
  while a title is typed. As much is left empty beneath the lines as what is said
  of a failed save comes above them, or goes, while a title is typed; that was
  not tried by touch.
  <!-- test: AppUITests.asMuchIsLeftEmptyBeneathTheLinesAsWhatIsSaidOfSavingComesAndGoesWhileATitleIsTyped -->
  <!-- test: AppUITests.eachPaneIsDrawnWhereItsLayoutPutsIt -->
  <!-- test: AppUITests.theLinesStayWhereTheyAreWhileATitleIsTypedAndAsTheKeypadComesBack -->
  <!-- test: AppUITests.theRoomTheKeypadGaveUpIsLeftEmptyBeneathTheLinesWhileATitleIsTyped -->
  <!-- test: AppUITests.aKeyATapOnALineOrAScreenOfAnotherWidthShowsTheEditedLineOnceATitleIsTyped -->
- The toolbar holds Graph, Variables, Undo and a menu with Redo, Clear worksheet,
  Help and Licences, and the system's tab bar the keypad's five tabs.
  Where a toolbar at the side has no room above the tabs for all four, as on a
  closed phone with something playing, the system puts Variables into the menu
  first, then Graph, marked while the graph shows, and takes them out once there
  is room. The app gives it the order and reads no size. On its side a closed
  phone has room above the tabs for the menu alone, which then has Undo too:
  `make test-ui` finds that Graph has left the bar there. No test covers the rest:
  it was seen in a simulator with a Live Activity, with audio playing, with the
  location in use and on both sides.
  While a divider's title is typed Graph is in the menu of a toolbar at the side,
  as the system makes no room for its own keyboard there; `make test-ui` opens
  the menu then. A toolbar across the top, as on an iPhone that does not fold,
  keeps Graph then, and `make test-ui-ordinary` opens the menu there.
  Where the keyboard leaves no height for all of the menu, it
  scrolls to what is at its end.
  The menu is called More, which is the system's name for it, and the tab More is
  read aloud as More functions.
  <!-- test: AppUITests.theBarIsAtTheSideWhereThatSideAloneIsInset -->
  <!-- test: AppUITests.theMenusLabelIsNoTabs -->
  Undo undoes the latest step, and its menu, on a long press,
  holds Undo and Redo. A step undone puts the caret where it was before the step, and
  one redone where it was after it, whatever the line holds and wherever the caret has
  been since: the keypad goes back to the line it edited then, and unfolds its section
  if that is another. So a key pressed again after an undo types where it did. What was
  selected is not selected again. A drag of a slider is one step, and after it the
  caret is at the end of its last value, if its line is the one edited. The window's undo manager, which a shake, a
  three-finger swipe and ⌘Z reach, undoes and redoes the same steps, one
  at a time; Undo and Redo go through it, so the two stay together, and an
  action it holds for a step the history let go undoes no other step, past
  200 steps as before them.
  With nothing to undo Undo is dim and a tap on it does nothing. If there is a step
  to redo its menu still opens, and in the bar it is read as "Undo, nothing to undo"; if
  there is none the system reads it as dimmed. Redo in the menu is dim, and read so, with
  nothing to redo. `make test-ui` undoes the only step there is, and then finds Redo
  in both menus and uses it.
  <!-- test: AppUITests.undoIsDrawnAsDisabledWhereItsMenuHasRedoAlone -->
  <!-- test: AppUITests.undoAndRedoGoThroughTheHistoryAndTheKeypadFollows -->
  <!-- test: AppUITests.aKeyUndoneAndPressedAgainIsTypedWhereItWas -->
  <!-- test: AppUITests.aStepMadeInAnotherLineTakesTheKeypadBackThere -->
  <!-- test: AppUITests.aDragOfTheEditedLinesSliderIsUndoneToWhereTheCaretWas -->
  <!-- test: AppUITests.anOperationWithAReplacementIsUndoneToTheLineActedOn -->
  <!-- test: AppUITests.eachDrawnStepUndoneAndRedoneLeavesTheTreeAndTheCaretAsTheyWere -->
  <!-- test: AppUITests.theWorksheetRendersWithItsToolbar -->
  <!-- test: AppUITests.theSystemsUndoAndRedoGoThroughTheHistoryStepByStep -->
  <!-- test: AppUITests.theToolbarGoesThroughTheManagerSoTheTwoStayTogether -->
  <!-- test: AppUITests.anActionLeftFromAStepTheHistoryLetGoUndoesNoOtherStep -->
  <!-- test: AppUITests.withNoManagerTheToolbarGoesToTheSession -->
  <!-- test: AppUITests.pastTheMostStepsKeptEachActionStillUndoesOnlyItsOwnStep -->
  <!-- test: AppUITests.twoStepsMadeBeforeOneFollowAreEachRegistered -->
- An iPhone that does not fold is used upright: the app does not turn as the phone
  does, nor start on its side. On an iPhone Duo it turns. Before the first frame
  the app goes by the shape of the screen, which on an iPhone Duo is under one and
  a half times as long as wide, closed and open, and on any other iPhone over one
  and three quarters. A phone the system says has a hinge turns the app too,
  whatever its screen, once the app is in use. `make test-ui-ordinary` turns an
  iPhone 17 to each side, and `make test-ui` has the app turned on a closed iPhone
  Duo. No test has an iPhone Duo opened, nor a phone with a hinge and a longer
  screen.
  <!-- test: AppUITests.onlyTheScreensOfAnIPhoneDuoAreShapedToFoldEitherWayUp -->
- Graph shows and hides the graph. In regular
  width it is at the left of the lines and the keypad when the space is wider
  than tall, and above the lines otherwise. At the left it ends where a fold
  from top to bottom begins, and the lines and the keypad start where the fold
  ends, or the two meet in the middle where there is none. With no graph the
  gap in a wide keypad is on that fold, and the digits are where they are with
  the graph.
  In compact width it takes the keypad's
  place, and has what the lines leave as well, so with a line or two it is taller
  than the keypad, and with many it is as tall. The lines are then at the top.
  They slide there and back as the graph opens and closes, but for Reduce Motion.
  The height goes by the lines alone, with what is above and beneath their list:
  no curve and no row of a slider changes it, and a line or an answer that comes or
  goes slides it. While a slider is dragged it gets lower where a value makes a row
  taller, and higher again only once the finger is off. A tap, a drag or a long press that selects brings the
  keypad back.
  <!-- test: AppUITests.inCompactWidthTheGraphTakesTheKeypadsPlaceUntilALineIsTouched -->
  <!-- test: AppUITests.aGraphInTheKeypadsPlaceHasWhatTheLinesLeaveAndNoLessThanTheKeypad -->
  <!-- test: AppUITests.fewLinesLeaveTheGraphMoreThanTheKeypadHas -->
  <!-- test: AppUITests.theLinesKeepTheMostRoomTheyHadWhileASliderIsDragged -->
  <!-- test: AppUITests.inRegularWidthTheGraphIsBesideOrAboveTheLinesAndTheKeypadStays -->
  <!-- test: AppUITests.eachPaneIsDrawnWhereItsLayoutPutsIt -->
  <!-- test: AppUITests.openedOnItsSideTheGraphAndTheLinesMeetAtTheFold -->
  <!-- test: AppUITests.onlyAFoldThatCrossesFromTopToBottomPartsTheSides -->
  <!-- test: KeypadTests.openedOnItsSideNoKeyIsOnTheFold -->
  <!-- test: KeypadTests.theDigitsAreInOnePlaceWithTheGraphAndWithout -->
  <!-- test: AppUITests.theScreenRendersWithTheGraphShownAndHidden -->
- With a whole line selected that has a curve, the bubble beside it starts with
  Plot, but where the line is an equation other than `y = …`: there Solve comes
  first. A tap on Plot plots the line, one step to undo, and shows the graph. It
  ends the selection with the caret at the line's end, and the next tap on the
  line only places the caret, so the next key adds to the line. A line has a
  curve when it says an expression with a free name, or `y = …` with no y, with
  the names defined above it given their values and each other name it needs
  given one by Plot. A line a badge made has its result's, when that is an
  expression. So has a line that holds a derivative, an integral, a sum, a
  product or a limit, once it has an answer: `d/dx x²` is drawn as 2x, and
  `∫ x dx` as the antiderivative shown, which is drawn only if the engine checked it,
  and `d/dx 3x` as the level line 3. `d/dx (3x + c)` is that line too, over x
  whatever c is. A call of a function defined above has the curve of what it
  says, and a definition of a function of one name has its curve over that name.
  A function of two is not offered Plot. A system of equations has a curve for
  each row, told of below.
  <!-- test: AppUITests.plotIsOfferedOnTheWholeLineAndDrawsItsCurveInOneStep -->
  <!-- test: AppUITests.aKeyAfterPlotAddsToTheLineAndUndoAfterPlotLeavesTheLine -->
  <!-- test: OperationsTests.anExpressionInOneFreeNameAndAnEquationOfYHaveACurve -->
  <!-- test: OperationsTests.aDefinitionOfAFunctionOfOneNameHasItsCurveOverThatName -->
  <!-- test: OperationsTests.whatIsNotAHeightOverOneNameSaysWhy -->
  <!-- test: OperationsTests.plotsExampleIsTypedAndHasACurve -->
  <!-- test: WorksheetTests.aLinesCurveIsOfWhatItSaysWithItsNamesGivenTheirValues -->
  <!-- test: WorksheetTests.aFunctionOfOneNameAndACallHaveTheCurveOfWhatTheFunctionSays -->
  <!-- test: WorksheetTests.aPlottedFunctionAndACallFollowItAndOneLeftWithNoCurveSaysWhy -->
  <!-- test: WorksheetTests.aLineABadgeMadeHasTheCurveOfItsResultIfThatIsAnExpression -->
  <!-- test: WorksheetTests.aLineThatHoldsATemplateTheEngineWorksOutHasTheCurveOfItsAnswer -->
  <!-- test: WorksheetTests.anAnswerThatHasLostTheOneNameOfItsQuestionIsALevelLineOverIt -->
  <!-- test: WorksheetTests.aLineThatPutsSomethingInPlaceOfANameIsOverWhatIsPutThere -->
  <!-- test: OperationsTests.anAnswersCurveIsOverANameOfItsQuestion -->
  <!-- test: WorksheetTests.aLevelLineIsOverTheNameItsQuestionDifferentiatesBy -->
  <!-- test: AppUITests.aDerivativeIsDrawnFromItsAnswerAndNeverFromTheAnswerOfTheLineAsItWas -->
- A curve is over x, t, θ or the last of its line's names, the first of those
  there is. Plot defines each other name that has no value as 1, in one step
  with the curve, and an undo gives back every line's answer. The definition
  goes above the first definition that uses the name and that the line, or
  one below it, is worked out from, or else straight above the line. Plot is
  not offered where a name it needs is x or y, is defined on a line below, or
  is what the line differentiates or integrates by, or where a value for it
  would take another plotted line's curve or leave another line refused; a
  line already plotted says which. While a definition waits for its answer
  that is judged by the names it uses, so a plotted line that is waiting too
  may hold Plot back until it has one. One that has lost a value is offered
  Plot again, and nothing is defined until it is tapped.
  <!-- test: OperationsTests.aCurveOfSeveralNamesIsOverXThenTThenThetaThenTheLastOfThem -->
  <!-- test: OperationsTests.eachRefusalAboutANameSaysWhichNameAndWhy -->
  <!-- test: WorksheetTests.eachNameIsDefinedAboveTheFirstLineThatNeedsIt -->
  <!-- test: WorksheetTests.aDefinitionGoesAboveOneThatALineFurtherDownUses -->
  <!-- test: WorksheetTests.plotIsNotOfferedWhereALineBelowWouldBeRefused -->
  <!-- test: WorksheetTests.anotherCurveIsNotLostThroughADefinitionTheEngineWorksOut -->
  <!-- test: WorksheetTests.aNameTheLineDifferentiatesByIsGivenNoValueWhateverElseItUses -->
  <!-- test: WorksheetTests.theNameBlamedIsTheOneADefinitionDifferentiatesBy -->
  <!-- test: WorksheetTests.twoCurvesThatLostTheSameValueAreEachOfferedPlot -->
  <!-- test: WorksheetTests.theCurveOfAFunctionsDefinitionIsOverItsParameterWhateverElseItHolds -->
  <!-- test: WorksheetTests.definingTheNamesAndPlottingIsOneStepAndUndoGivesBackEveryAnswer -->
  <!-- test: WorksheetTests.plotIsNotOfferedWhereAValueWouldTakeSomethingAwayAndSaysWhy -->
  <!-- test: WorksheetTests.aNameTheLineDifferentiatesOrIntegratesByIsNotGivenAValue -->
  <!-- test: WorksheetTests.aPlottedLineThatLosesAValueIsOfferedPlotAgainAndNothingIsDefinedMeanwhile -->
  <!-- test: WorksheetTests.aNameDefinedInAnotherSectionHasNoValueHereAndIsDefinedHere -->
  <!-- test: WorksheetTests.aNameThatIsAlsoATemplatesVariableIsDefinedForWhereItIsFree -->
  <!-- test: WorksheetTests.tenNamesAreDefinedAtOnceAndNoneWhenThereIsNoRoom -->
- Plot on a system of equations draws every row that is an equation in x and y once
  the letters with a value above have it, each where it is true, in one step to undo. Each
  has a colour and a dash of its own, a mark in front of the line and a place in the legend.
  The first has the line's own colour and each other the next that no line and no row above
  it has, which is worked out and not saved. Plot gives no letter of a system a value, as it
  may be what the system is solved for. A row that is not drawn says so by its number, as
  "Row 3: z has no value here, so it is not plotted.", and Plot is not offered where none is.
  <!-- test: AppUITests.eachRowIsDrawnInItsOwnColourInOneStepAndTheLegendSaysWhichIsWhich -->
  <!-- test: AppUITests.aRowThatCannotBeDrawnSaysSoAndTheOthersAreDrawn -->
  <!-- test: AppUITests.aPlottedSystemIsAsItWasOnceItIsSavedAndOpened -->
- Where its rows cross, a system with two or more of them drawn is marked at the solutions
  Solve gives, which are asked of the engine by the request that Solve makes. None is looked
  for on the curves. A mark is a point as any other is: it is touched, read and added to the
  worksheet as one. Where not every solution is a place, or none is, the line says why, as "There is no
  end of solutions. No crossing is marked.", and what Solve says where it refuses.
  <!-- test: AppUITests.theMarksAreTheSolutionsSolveGives -->
  <!-- test: AppUITests.aSystemWithNoCrossingDrawsItsRowsAndSaysWhy -->
  <!-- test: AppUITests.aChangeOfTheLineTakesTheMarksAwayUntilTheyAreAskedForAgain -->
  <!-- test: AppUITests.aSliderARowUsesMovesItAndTheMarksAreAskedForOnceItRests -->
- The graph is in a thin frame with rounded corners, and beneath it a legend
  has each curve once, in the order of their lines: the mark the curve's line
  has, then the line, or the row of a system, as it is typed, after the name of the
  badge that made it if one did. It is one row, which scrolls sideways where the curves do not
  fit, and they are then as far apart as has one of them cut off at its end, so it
  is seen that there are more; only a first curve that alone ends just there is not
  cut. There is none with no curve, nor where it would leave the graph less
  than two fifths of its space or 140 points. VoiceOver reads each curve in it
  as one element.
  <!-- test: AppUITests.eachCurveIsOnceInItWithTheMarkItsLineHas -->
  <!-- test: AppUITests.aLineABadgeMadeSaysWhichBadge -->
  <!-- test: AppUITests.whereTheyDoNotFitOneIsCutOffAtTheEnd -->
  <!-- test: AppUITests.aCurveTakenAwayLeavesItAndWithNoneItTakesNoRoom -->
  <!-- test: AppUITests.theLegendTakesWhatItNeedsUnlessTheGraphWouldHaveTooLittle -->
- Beneath the graph, and its legend if it has one, is a slider for each name
  the plotted lines use whose definition is one plain number, a whole number or
  a decimal with at most nine digits before the point and nine after. It shows
  the name, its value and the two ends of its range, each edited in place. Ends
  that are no range stay as they are typed, with a sentence that says why, and
  the slider keeps the range it had. The sliders take two fifths of the graph's
  height before they scroll, and then half of a row shows, for which they may
  take up to three fifths. Where a row is so tall that this is one row alone, as at
  the largest text size, a third of the next shows, for which they may take seven
  tenths, or the first is itself cut off. VoiceOver reads each as one element and adjusts it
  five steps at a time, 1 in the range it starts with.
  <!-- test: AppUITests.endsThatAreARangeAreTakenOnceAndShownWithAMinusSign -->
  <!-- test: AppUITests.endsThatAreNoRangeStayWithTheReasonUntilEitherIsPutRight -->
  <!-- test: AppUITests.theSlidersTakeWhatTheyNeedUpToTheirShareAndTheGraphHasTheRest -->
  <!-- test: AppUITests.whereRowsAreHiddenHalfOfOneShows -->
  <!-- test: AppUITests.whereRowsAreTallTheFirstNeverLooksLikeTheOnlyOne -->
  <!-- test: WorksheetTests.anAdjustmentIsFiveStepsAndStopsAtAnEnd -->
- Moving a slider types the definition again as an exact decimal, a
  multiple of a round step or an end of the range, so `x^a` at 0.2 has the
  exponent 1/5 and a point at −1. The range is −10 to 10 until it is changed
  or a value typed outside it is moved, and is saved.
  <!-- test: WorksheetTests.eachNameACurveUsesThatIsAPlainNumberHasOneSlider -->
  <!-- test: WorksheetTests.movingItGivesEveryLineBelowTheExactValueAndTheCurveAtOnce -->
  <!-- test: WorksheetTests.whatIsWrittenAsADefinitionReadsBackAsTheSameNumber -->
  <!-- test: WorksheetTests.aStepIsRoundAndAtMostAHundredthOfTheRange -->
  <!-- test: WorksheetTests.aValueIsAMultipleOfTheStepOrAnEnd -->
  <!-- test: WorksheetTests.aRangeThatIsEmptyReversedOrNotOfNumbersIsRefusedWithASentence -->
  <!-- test: WorksheetTests.aValueTypedOutsideTheRangeWidensItAndIsKeptOnlyOnceMoved -->
  <!-- test: WorksheetTests.aRangeIsAStepOfItsOwnAndBringsAValueOutsideItToItsNearerEnd -->
  <!-- test: WorksheetTests.deletingTheDefinitionTakesTheSliderAndUndoGivesItBackWithItsRange -->
  <!-- test: WorksheetTests.aValueOfZeroThatLeavesNoCurveKeepsTheSlider -->
- One drag of a slider is one step to undo, and so is one adjustment by
  VoiceOver. An undo or any other change in the middle of a drag ends it, and
  a finger that moves on begins a step of its own. While one slider is
  dragged no other can be. Each value of a drag moves the curves and is given
  to be saved. While it moves the engine is asked for no line, so no line
  goes ahead of the curves in its queue; the lines are worked out once it has
  rested a quarter of a second or ends. A curve that takes the name through another definition
  follows as it moves where the native arithmetic gives that definition, and
  otherwise once it rests. So does a curve of an answer the engine gives, as
  a derivative's or a badge's line's, which stays as it was meanwhile. What the engine is already working out for a line
  that does not use the name is left to end, and the curves wait for it.
  `make test-ui-graph` makes a drag and its undo by touch, in a simulator.
  <!-- test: WorksheetTests.aDragIsOneStepAndOneThatEndsWhereItBeganIsNone -->
  <!-- test: WorksheetTests.whileASliderMovesOnlyWhatTheCurvesNeedIsStartedAndNothingIsAskedOfTheEngine -->
  <!-- test: AppUITests.eachValueOfADragMovesTheCurveAndTheEngineIsAskedForNoLineUntilItEnds -->
  <!-- test: AppUITests.aDragThatRestsHasItsLinesWorkedOutAndGoesOnAsTheSameStep -->
  <!-- test: AppUITests.anUndoOrAnotherChangeInTheMiddleOfADragEndsIt -->
  <!-- test: AppUITests.aTitleEditedInTheMiddleOfADragEndsIt -->
  <!-- test: AppUITests.askingForAReplacementOnTheSlidersLineEndsTheDragAndCancelKeepsItsValue -->
  <!-- test: AppUITests.aFingerThatMovesOnAfterAnUndoMakesAStepOfItsOwn -->
  <!-- test: AppUITests.eachAdjustmentIsAStepAndNoOtherSliderMovesDuringADrag -->
  <!-- test: AppUITests.aSliderOfTheLineTheKeypadEditsLeavesNoOldValueForTheNextKey -->
  <!-- test: AppUITests.aDragLeftWithTheAppIsSavedAndOpensWithItsValueAndRange -->
  <!-- test: AppUITests.aCurveThatTakesTheNameThroughADefinitionFollowsWhileTheSliderMoves -->
  <!-- test: AppUITests.aCurveOfAnAnswerOfTheEnginesStaysUntilTheSliderRests -->
- The lines are still while a slider moves. Its own line shows the number
  with as many digits after the point as the slider's step has, `2.0`
  between `1.8` and `2.2`, and has no answer beside it, but keeps the room
  that took; `2.0` is not what is typed or saved. A line that uses the name
  keeps the answer it had when the slider last rested, dimmed but for what is
  grey already, until its next one comes, however long the engine takes, and one that said why it has no
  curve goes on saying so. No touch turns a dimmed answer and VoiceOver does
  not read it. Once the slider rests or the drag ends each line has its
  answer as it comes, one of the engine's a moment after the rest, and a
  row may then change height. The edited line, where the slider moves it, is scrolled into view as
  it begins to move and not at each value.
  <!-- test: WorksheetTests.aLineASliderMovesKeepsItsAnswerUntilTheNextOne -->
  <!-- test: WorksheetTests.anAnswerTheSliderComesBackToIsStillHeld -->
  <!-- test: WorksheetTests.aSliderThatMovesOnHoldsTheAnswersOfItsLastRestOrTheOnesBeforeWhereNoneCame -->
  <!-- test: WorksheetTests.whyALineHasNoCurveIsHeldWithIt -->
  <!-- test: WorksheetTests.aMovingNumberHasTheDigitsAfterThePointTheStepHas -->
  <!-- test: AppUITests.noRowChangesHeightUntilTheSliderRests -->
  <!-- test: AppUITests.aMovingNumberIsAsWideAtEachValueWithAsManyDigitsBeforeThePoint -->
  <!-- test: AppUITests.aLineThatUsesTheNameHasAnAnswerUntilTheEngineGivesTheNext -->
  <!-- test: AppUITests.anUndoOrAnEditHoldsNothing -->
  <!-- test: AppUITests.aValueThatIsTheOneThereIsMovesNothing -->
  <!-- test: AppUITests.whatIsOverTheLineTakesNoRoom -->
- While Plot is offered, a touch and hold on the line lifts it, and a drop on
  the graph, or on the Graph button, plots it as a tap on Plot does. A drop
  anywhere else, or of a line whose selection has changed since, changes
  nothing. `make test-ui-graph` makes the drop by touch, in a simulator.
  <!-- test: AppUITests.aLineDroppedOnTheGraphIsPlottedAsPlotDoesAndOnlyWhilePlotIsOffered -->
- The label of a marked point has the button Add to worksheet, a plus beside its
  coordinates in the largest text sizes and where the graph is too short, which puts the
  point in a line of its own straight below its curve's, with each coordinate
  exact where the engine has that. The label held is lifted, and a drop of it
  on the lines does the same. The line is one step to undo, its section is
  unfolded, the lines scroll to it, and the edited line stays as it is. A
  point where curves meet goes below the line of the first. One whose height
  is not known has no button and is not lifted, and one the graph marks no
  longer is not taken. A line and a point are lifted as types of their own, so
  a place that takes the one shows no sign of taking the other.
  <!-- test: AppUITests.aPointAddedIsALineStraightBelowItsCurvesAndOneStep -->
  <!-- test: AppUITests.aPointWithNoKnownHeightIsNeitherLiftedNorAdded -->
  <!-- test: AppUITests.onlyAPointTheGraphStillMarksIsTakenWhereItIsDropped -->
  <!-- test: AppUITests.aPointWhoseExactFormCameWhileItWasHeldIsAddedAsThat -->
  <!-- test: AppUITests.aPointAddedToAFoldedSectionUnfoldsIt -->
  <!-- test: AppUITests.aLineAndAPointAreNeverTakenForEachOther -->
  <!-- test: AppUITests.aLineAndAPointAreOfTypesOfTheirOwnThatTheAppDeclares -->
- A plotted line starts with its curve's mark, its colour and its dash, and a
  tap on it takes the curve away. The curve follows the line through edits,
  undo and redo and the values it uses. A line that no longer has a curve
  keeps its mark, faint and crossed, and says why; for a line the engine
  cannot sample, as Bessel's function, that is once the graph has been
  shown. A slow curve holds up no key, and is sampled behind the lines'
  results. Which lines are plotted, and
  in which colours, is saved.
  <!-- test: AppUITests.theCurveFollowsItsLineAndIsNeverOfTheLineAsItWas -->
  <!-- test: AppUITests.aCurveStaysWhileAValueItUsesChangesUntilItIsSampledAgain -->
  <!-- test: AppUITests.aLineTheEngineCannotDrawSaysSoAndKeepsItsMark -->
  <!-- test: AppUITests.aCurveThatIsHeldHoldsUpNoKeyAndALineTypedMeanwhileIsAnswered -->
  <!-- test: AppUITests.aPlottedLineIsSavedAndTheNextLaunchDrawsItInItsColour -->
  <!-- test: AppUITests.theScreenRendersWithAPlottedLineAndOneThatIsNotDrawn -->
- Curves with fewer gaps in their lines are drawn lower: solid, then dashed,
  then dashed and dotted, then dotted. So where two run together the lower one's
  colour shows through the other's gaps, whichever was plotted first. Where two
  are shown to be the same and have the same dash, the upper one's dashes fall
  between the other's, and a solid line has gaps over another.
  <!-- test: GraphTests.aDashedCurveShowsOverASolidOneWhicheverIsFirstAndBeforeTheyAreShownToBeTheSame -->
  <!-- test: GraphTests.bothShowWhereTheirDashIsTheSame -->
  <!-- test: GraphTests.eachOfThreeWithTheSameDashIsSeen -->
  <!-- test: GraphTests.aCurveUnlikeTheOthersHasTheLineOfItsStyle -->
- A plotted line whose curve the engine shows to be the same as one drawn before
  it says so under it, and names that one by its colour and dash: "The same as
  the amber, solid curve from x = −9.9 to 9.9, wherever both have a value." The
  ends are rounded inward, so it is true of what is off the screen
  too and stays while the graph is moved. They are said again only once the graph
  has rested. Where the two are shown to be the same on each side of a break, as
  tan x and sin x/cos x, it says "along parts of x". Of more than one such curve
  it names the first. Only the first 6 curves are compared, and two level lines
  are not. `make test-ui-graph` scrolls the lines by touch to the end of the
  sentence at the largest text size, in a simulator.
  <!-- test: AppUITests.aLineWhoseCurveIsTheSameAsAnEarlierOnesSaysSoAndIsDrawn -->
  <!-- test: GraphTests.theLaterOfTwoThatAreTheSameSaysSoAndNamesTheFirst -->
  <!-- test: GraphTests.itStaysAsItIsWhileTheGraphMovesAndIsSaidAgainOnceItRests -->
  <!-- test: GraphTests.itGoesAtOnceWithTheHeightOfEither -->
  <!-- test: GraphTests.whereItIsInPartsItSaysPartsAndWhereItIsNotShownItSaysNothing -->
  <!-- test: PlottingTests.neitherEndIsEverOutsideTheSpan -->
  <!-- test: WorksheetTests.aPlottedLineKeepsItsNumberAsItIsEditedAndSaysWhyItHasNoCurve -->
  <!-- test: WorksheetTests.aPlottedLineWaitsForTheValuesItUses -->
- The divider key, on the tab More, starts a new section
  at the line the keypad edits, and each line it moves there is drawn as it
  is typed. A divider's title is edited in place, a run
  of edits to it one step to undo, and a title the worksheet does not allow
  is refused; a tap on the divider folds its section away, showing how many
  lines it holds, or unfolds it, and a key for a line in a folded section
  unfolds it. A title is at one size, as it is typed and as
  the worksheet opens, and in the largest text; one wider than its row takes as many
  rows as it needs, and so does what is in the place of none. Return ends a title, and
  what is pasted on more than one row is one. The rule begins after a title's letters,
  and a tap on it folds the section, which leaves the title where it was. `make test-ui`
  types, opens and taps them. In the largest text how many lines a section holds
  is beneath its title, which is seen in pictures and held by no test.
  <!-- test: AppUITests.aFieldHasRoomBesideATitleThatFitsAndTheRowForOneThatDoesNot -->
  <!-- test: AppUITests.aTitleIsOneLineOfWhatIsInItsField -->
  <!-- test: AppUITests.theDividerKeyStartsASectionWhereTheNamesStartAfresh -->
  <!-- test: AppUITests.aLineADividerMovesIsDrawnAsItIsTyped -->
  <!-- test: AppUITests.aLineBelowTheOneDividedAtIsDrawnAsItIsTyped -->
  <!-- test: AppUITests.aLineIsDrawnAsItIsTypedAfterADividerIsUndoneAndRedone -->
  <!-- test: AppUITests.aTitleIsEditedInPlaceAsOneStepAndOneNotAllowedIsRefused -->
  <!-- test: AppUITests.aTapOnTheDividerFoldsTheSectionAndAKeyForALineInItUnfoldsIt -->
  <!-- test: AppUITests.theWorksheetRendersWithAFoldedSection -->
- The app is dark whatever the system is set to, as its screen is graphite
  in both appearances, so every word on it, in its toolbar and in its
  sheets reads the same in light mode.
  <!-- test: AppUITests.theAppIsDarkWhateverTheSystemIsSetTo -->
- The app's icon is one line on a dark ground, along y² = x²(x + 1) stretched
  up a little: it closes into an O, crosses over itself as an x and opens out
  into two arms, from pale amber to orange. It is the same in the light and the
  dark look. In the tinted and the clear look the line is white, for the system
  to colour, and keeps the shadow where it crosses itself. A program draws it,
  and what it draws is what is committed.
  <!-- gate: scripts/check_icon_is_current.sh -->
- Variables, drawn as a list and read by VoiceOver as Variables, opens a
  panel that lists each section's names and values, by section, a name
  whose definition failed with its sentence; a tap on a name scrolls the
  worksheet to the line that defines it. A value is in the form its line was turned
  to, and beneath it is what the line says of it, as "Only where c ≠ 0". A number
  too wide for its row is its decimal there, as `≈ 1498.876313` for a fraction of
  hundreds of digits, which is asked for where the engine gave the number alone;
  until it comes, or where there is none, the number fades out at the row's end, as a
  long value with letters in it does. Its line goes on showing it as it did.
  VoiceOver reads each row as one button, the name and its value as it is shown, with
  what is beneath it, or why it has none. The panel has the app's background, as an
  entry of Help over the lines has, so nothing of the keypad shows through it. A
  section's heading is its title, or that it has none, but the one section of a
  worksheet has no heading while it has no title. A name, its value and a heading grow
  with the text, and a heading wraps. `make test-ui`, and `make test-ui-ordinary` in
  an iPhone that does not fold, have the system's accessibility audit look at the
  panel at its full height.
  <!-- test: AppUITests.theNamesTypedAreListedWithTheirValuesAndATapSendsTheirLine -->
  <!-- test: WorksheetTests.aValueIsInTheFormItsLineIsTurnedTo -->
  <!-- test: AppUITests.aNumberWiderThanItsRowIsShownAsItsDecimal -->
  <!-- test: AppUITests.theDecimalOfANumberTheEngineGaveIsAskedForWhereTheNumberIsTooWide -->
  <!-- test: AppUITests.whereAValueHoldsIsReadAfterItAsAtItsLine -->
  <!-- test: AppUITests.theVariablesButtonIsAListLabelledVariables -->
  <!-- test: AppUITests.aSectionWithNoTitleIsHeadedAsUntitledButNotOneAlone -->
- The maths of a line takes a touch above and beneath itself to the edges of its row,
  and its answer nearly so far above, as it may be beneath the maths, and each
  a little past its sides. Neither takes one of the next row's.
  <!-- test: AppUITests.noReachGoesPastTheRowOrOntoTheMaths -->
- A tap on a line moves the caret as the finger lifts, so a key pressed
  straight after goes in where the tap was. The first tap of a double tap
  acts so too: in what is selected already it shows the selection a level
  wider until the second tap selects the node there.
  VoiceOver's double tap on a line acts as a tap at its middle. After the maths of
  the edited line it has the cursor, as "in the denominator, after 3": a swipe up
  or down on it moves the cursor a place on or back, and it has actions to select
  what is there, the whole line, or nothing.
  <!-- test: AppUITests.voiceOverMovesTheCursorAPlaceAtATimeToEachEndAndSelectsThere -->
- VoiceOver says what comes of the line typed in last, its answer or why it has
  none, once that has stood for a second. Nothing is said of a line that is opened,
  nor of one that is answered again as another is typed in.
  <!-- test: AppUITests.whatIsSaidOfALineIsWhatIsAtItsRight -->
  <!-- test: AppUITests.aDoubleTapSelectsTheSameAfterTheTapThatBeginsIt -->
  <!-- test: EditorTests.activatingAnExpressionTapsItsMiddle -->
  <!-- test: EditorTests.aTapIsTheSecondOfTwoOnlySoonAfterAFirstInItsPlace -->
  <!-- test: EditorTests.whatCanBeLiftedWaitsForTheTouchesOnTheLineFromTheMomentTheyAreTold -->
- A double tap or a long press on a part of a line selects the node there, as
  does a tap where the cursor is, and the button at the end of the line selects
  all of it. A drag across a line that begins mostly sideways, or one in any
  direction after a long press, selects the run from where it began to where it
  is, reaching round a template it starts or ends inside. A drag that begins up
  or down is left to scroll the lines, whatever is selected, and one sideways on
  a line wider than its row scrolls that line, which also follows a selection
  dragged to its edge. Each further tap inside the selection widens it by one
  level, and the bubble beside the line shows the levels from that node to the
  line, a tap on one selecting it; on ∫₀¹ (x+1)/2 dx, four taps on x go from x
  to the numerator, the fraction and the integral. Any other tap clears the
  selection and moves the cursor, and a key acts over the selection. A selection
  has an amber outline a little outside the maths on every side, which takes no
  room, so the maths stays where it is.
  <!-- test: AppUITests.aSelectionsOutlineIsWholeAndTheMathsStaysWhereItWas -->
  <!-- test: AppUITests.fourTapsOnXReachTheIntegralAndTheChipsReadTheLevels -->
  <!-- test: AppUITests.aChipSelectsItsLevelAndATapElsewhereClears -->
  <!-- test: AppUITests.aKeyActsOverTheSelectionAndClearsIt -->
  <!-- test: AppUITests.aDoubleTapSelectsTheNodeThereAndEachTapInsideWidensIt -->
  <!-- test: AppUITests.aDragSelectsTheRunBetweenItsEndsAndOneThatSpansNothingClears -->
  <!-- test: EditorTests.aDragMostlySidewaysSelectsAndAnyOtherIsLeftToScroll -->
  <!-- test: AppUITests.aLineThatHoldsSomethingHasTheButtonAndATapOnItSelectsTheWholeLine -->
  <!-- test: AppUITests.aTapOutsideTheSelectionClearsItAndPutsTheCaretThere -->
  <!-- test: AppUITests.aDragAcrossXSquaredLessOneSelectsItWholeAndFactorGivesItsFactors -->
  <!-- test: AppUITests.aDoubleTapOnAnotherLineEditsItAndSelectsAndTheButtonSelectsTheWholeLine -->
  <!-- test: ExpressionCoreTests.aDragInOneRowSelectsTheRunBetweenItsEndsWhicheverWayItGoes -->
  <!-- test: ExpressionCoreTests.aDragThatSpansNothingSelectsNothing -->
  <!-- test: ExpressionCoreTests.aDragFromInsideATemplateReachesRoundIt -->
  <!-- test: ExpressionCoreTests.aPlaceIsHeldFromTheStartToTheEndOfASelectionAndInsideItsTemplates -->
- The line the keypad edits has a button at its end, an amber chevron, while it
  holds something and nothing in it is selected, but not while the graph has the
  keypad's place. Its room is kept as it goes and comes, and whether an answer is
  beside its line or beneath it goes by the room the button leaves in every line,
  so no row gets another height as its line begins to be edited. It takes a touch
  44 points across, and VoiceOver calls it Tools for this line. It is halfway down
  the line and its answer. Where that is out of view, as while the last of ten rows is
  typed at the largest text, it is at the edge of what shows of the line, and
  `make test-ui` presses it there.
  <!-- test: AppUITests.itIsHalfwayDownARowWhereThatIsInView -->
  <!-- test: AppUITests.allOfItIsInViewWhereverATallRowIsScrolled -->
  <!-- test: AppUITests.itStaysInItsRow -->
  <!-- test: AppUITests.aRowIsAsTallWhetherOrNotItsLineIsEdited -->
- The tools for a line are in a bubble beside it, of the system's glass, as
  light as the toolbar's and with nothing beneath to be seen through it, and one
  row high. It is 4 points above the line where there is room for it in the
  lines' own space, and for the line before with it, and otherwise beneath, or
  above with the line before cut off where there is no room beneath. It takes no
  room, so its line stays where it is as it comes or goes. The lines on its side
  of that line move away by its height for as long as it is there, up or down,
  and back as it goes, so it is over none of them and each can be read and
  touched. Beneath the line, where less than two bubbles' height is left under
  the bubble, as at the largest text size on a small phone, they stay, so that a
  result that was asked for is in view, and the bubble is over the line there.
  The list scrolls no further for that, so at its top the first line can be out
  of view by as much while the bubble is there. The bubble moves with its line
  and is not on screen without it. It is never on the fold of a phone that
  opens, and where it is not next to its line for that, no line moves. Where a
  line leaves room on neither side, as one as tall as the list, the bubble is
  over the end of it that the caret's row is not at, or else where it hides less of
  the maths, so over an answer or a sentence beneath that. Where the tools do not fit, three dots in the bubble
  open a menu of every one, in the same order, with a tick at the level
  selected, and the tools scroll sideways as well and fade at the edge. An
  operation's example is shown by a long press in the bubble, not in the menu.
  Delete does not scroll, and is a bin with no word, which VoiceOver calls
  Delete; where the first tool would not be whole beside it, it is in the menu
  alone. While what goes in place of a name is filled in, the button and the
  bubble are for that, and the bubble is over the last of the lines. Touches of
  the button, the bubble and its menu are made by `make test-ui`, at the largest
  text size too.
  The bubble comes after the line and its answer in the order the elements are
  given to VoiceOver, which has not been heard on a phone. VoiceOver takes the
  rows by how high up each begins, with its bubble. No test covers that order.
  <!-- test: AppUITests.theLikeliestToolComesFirst -->
  <!-- test: AppUITests.theLinesOnTheBubblesSideGiveWayAndTheLineBeforeItIsInViewWhereItCanBe -->
  <!-- test: AppUITests.theLinesAboveTheEditedOneAreThoseBeforeItInEverySection -->
  <!-- test: AppUITests.theBubbleIsAboveItsLineWhereThereIsRoomAndOtherwiseBeneath -->
  <!-- test: AppUITests.whereThereIsRoomOnNeitherSideTheBubbleIsOverTheAnswerAndNotTheMaths -->
  <!-- test: AppUITests.theBubbleIsNeverOnTheFold -->
  <!-- test: AppUITests.theRowIsAsTallWithTheBubbleAsWithout -->
  <!-- test: AppUITests.aLineSelectedHasPlotTheOperationsThePathAndDeleteInThatOrder -->
  <!-- test: AppUITests.anInequalitySelectedWholeHasItsSentenceDrawn -->
- With a selection, the bubble shows a badge for each operation the table
  offers on it, then its path;
  a tap on a badge adds a line beneath holding the engine's result, set in under
  the line acted on, which is left as it was. On `x² − 1`, Factor gives
  `(x − 1)(x + 1)` on the next line. Each line shows its answer on its right, in the
  form a tap on it turns to, with ≈ before a form that is approximate, and
  VoiceOver reads it as "approximately" and the form; of solutions, before the
  value of each that is rounded. A list, as solve's roots are, is drawn item by
  item with a comma between: Solve for x on `x² = 4` shows `x = −2, x = 2`.
  <!-- test: AppUITests.selectingXSquaredLessOneAndTappingFactorShowsItsFactorsOnTheNextLine -->
  <!-- test: AppUITests.solvingXSquaredEqualsFourShowsBothRootsAsAList -->
  <!-- test: AppUITests.aRoundedSolutionIsReadWithItsOwnMarkAndNoneIsBeforeThemAll -->
  <!-- test: WorksheetTests.aListOfRootsIsAListFormOfItsItemsInOrder -->
  <!-- test: AppUITests.nothingSelectedOffersNoBadgeAndABadgeTapsOnlyWithASelection -->
  <!-- test: AppUITests.aTapOnAThirdTurnsItToItsApproximateDecimalAndBack -->
  <!-- test: AppUITests.aQuartersDecimalIsExactAndDrawnWithNoMark -->
  <!-- test: AppUITests.theScreenRendersWithABadgesLine -->
- A line an operation made shows the operation's name, small, above what
  it holds, as its badge gave it: "Factor", or "Differentiate by x". The
  name is an element of its own before the expression, so VoiceOver reads
  it first.
  <!-- test: OperationsTests.anOperationWithItsArgumentsIsCalledWhatItsBadgeSays -->
  <!-- test: AppUITests.aLineABadgeMadeSaysItsOperationAndALineTypedSaysNone -->
- Solve is the first tool of a system, and Plot comes after it, for the whole of it, whether the caret is in it, once the
  button at the line's end is touched, or it is selected. It says what it finds, "Solve for x and y",
  which is also what VoiceOver reads and the name of the line it makes. That line holds the
  system as it was typed and shows what every unknown is, in one step to undo. The tools then go,
  with the selection if the system was selected, and the list shows that line with its answer until a key,
  a touch or a drag, though the system goes out of view for it, as in the largest text. A system with a
  blank row has no such tool, and one with no letter to find says so. `make test-ui` types a
  system of two and one of three, solves each and undoes it.
  <!-- test: AppUITests.solveIsTheFirstToolOfASystem -->
  <!-- test: AppUITests.aSystemIsSolvedInOneStepAndUndoneInOne -->
  <!-- test: AppUITests.theLineThatSolvesASystemIsShownUntilAKeyOrATouch -->
  <!-- test: AppUITests.theLineThatSolvesASystemIsInViewOrItsAnswerIs -->
  <!-- test: AppUITests.aSystemBeingSolvedIsStoppedByACancel -->
  <!-- test: WorksheetTests.theEngineIsAskedForTheLettersTogetherOrForOneByItsName -->
  <!-- test: WorksheetTests.aSystemThatCannotBeSolvedIsOfferedNothing -->
  <!-- test: OperationsTests.aSystemWithNoLetterToFindSaysSo -->
  <!-- test: WorksheetTests.aFunctionInARowIsWhatItIsDefinedAs -->
- Where a capital letter of an equation or of a system fits as a matrix, Solve is for that matrix and names its
  size, "Solve for matrix X (3 × 2)", which VoiceOver reads as "3 by 2". The size is worked out from the matrices beside
  it, those on lines above among them, by one rule: the terms of a sum and the two sides are of one size, each
  matrix of a product has as many columns as the next has rows, and one with a power is square. Where that leaves
  the size open, as in A·X = 0, Solve is not offered and the line says why. Where a number may be there as well as a
  matrix, both are offered: for K·[1; 2] = [3; 6] "Solve for K" comes first, as the matrix would have entries left
  free. A letter that does not fit as a matrix, or that would have one row and one column where a number fits, is
  solved for as a number, and so is a small letter. Beside a letter that is sooner a matrix, or whose size is open,
  no other is offered as a number: A·X = a·B is solved for X, and for a where X has a value above. A row of a
  system selected alone is offered what it would be on a line of its own, with the matrices above in it. Where
  two capital letters have no value, each is solved for with the other as a number, and among "Other letters…" of a
  system each letter is one.
  <!-- test: OperationsTests.aNumberIsNotSolvedForBesideALetterThatIsSoonerAMatrix -->
  <!-- test: WorksheetTests.aRowOfABraceSeesTheMatricesAbove -->
  <!-- test: OperationsTests.theSizeIsTheOneThatEachFormOfEquationGives -->
  <!-- test: OperationsTests.aLetterThatMayBeANumberOrAMatrixIsOfferedAsEach -->
  <!-- test: OperationsTests.whereTheOthersDoNotFixTheSizeNothingIsOffered -->
  <!-- test: OperationsTests.whatIsSaidWhereNothingIsOfferedIsWhy -->
  <!-- test: OperationsTests.aLetterThatIsNoMatrixIsSolvedForAsANumber -->
  <!-- test: WorksheetTests.theEngineIsAskedForAMatrixOfTheSizeThatThoseAboveFix -->
- A letter with a value above is not solved for in an equation either. Where every letter has one, nothing is offered
  and the line says so.
  <!-- test: OperationsTests.whatIsSaidWhereNothingIsOfferedIsWhy -->
- "Other letters…", which VoiceOver reads as "Solve for other letters", is after Solve where a
  system has a letter that is not solved for, or more unknowns than rows. It opens a row above
  the keypad with a key for each letter, ringed and in amber while it is on, those Solve picks to
  begin with, under the name the line will have. Solve or `EXE` adds the line, in one step; neither does anything
  while no letter is on. The other keys are dim, as nothing is typed. Cancel, a touch on a line and an undo
  close the row and add nothing, as they do the row of Substitute. The letters are on one row with the buttons
  where they fit, and otherwise on one of their own that scrolls sideways.
  <!-- test: WorksheetTests.otherLettersAreForASystemThatHasThem -->
  <!-- test: AppUITests.otherLettersAreTurnedOnAndOffAndTheKeypadSolvesForThem -->
  <!-- test: AppUITests.theChoiceIsClosedWithNothingAdded -->
  <!-- test: AppUITests.theRowOfLettersRenders -->
- A letter of a system that a line above gives a value is that number, and the system's line
  says so where an answer would be, as "x is 2, from above", and the line that solves it
  beside its name. Up to three are said with their numbers; more, or one that is no number of
  up to 8 characters, are said to have values above. A letter that is solved for and is
  defined above later refuses the line, and says that it cannot be the variable.
  <!-- test: WorksheetTests.aLetterWithAValueAboveIsThatNumberAndTheLineSaysSo -->
  <!-- test: WorksheetTests.anUnknownThatIsDefinedLaterRefusesTheLine -->
  <!-- test: AppUITests.aLetterWithAValueAboveIsNotOffered -->
- A system that is solved is saved with its letters and its answer, and is as it was once it is
  opened: for two letters or more in version 10 of the file, and for one in version 9.
  <!-- test: WorksheetTests.aSystemSolvedIsSavedAndReadBackWithItsAnswer -->
- A tap on "Substitute for x" asks what goes in place of `x`: a row above
  the keypad shows `x =` and an empty slot, which the keypad fills in the
  editor a line is typed in, and the line acted on stays as it is. `EXE`
  adds the line, in one step to undo. It does nothing while the slot is
  empty, or holds what does not read or is not an expression, and the last
  two say what is wrong, in words that scroll where the row is as tall as the lines
  have room for, as in the largest text. Cancel or a touch on any line closes the row and
  adds nothing; a section folded, a title edited, a divider and an answer
  that comes leave it open. Undo, from the toolbar or the system, closes
  the row and leaves the worksheet and its steps as they are, and the next
  takes a step back; Redo does nothing while the row is open. The row is no part of the
  worksheet: what is typed in it is not saved.
  <!-- test: AppUITests.aTapOnTheBadgeAsksAndTheKeypadFillsTheSlotAndNotTheLine -->
  <!-- test: AppUITests.exeAddsTheLineInOneStepToUndoAndGivesTheKeypadBackTheLineActedOn -->
  <!-- test: AppUITests.exeDoesNothingWhileTheSlotIsEmptyOrDoesNotRead -->
  <!-- test: AppUITests.cancelOrATouchOnAnyLineClosesItAndAddsNothing -->
  <!-- test: AppUITests.anUndoClosesItAloneAndTheNextUndoTakesAStepBack -->
  <!-- test: AppUITests.aRedoWhileItIsOpenDoesNothingAndTheStepIsThereToRedoOnceItIsClosed -->
  <!-- test: AppUITests.theSystemsUndoClosesWhatIsFilledInAndLeavesEveryStepToUndoAndRedo -->
  <!-- test: AppUITests.whatClosesWhatIsFilledInOtherwiseLeavesNoActionOfIt -->
  <!-- test: AppUITests.aStepMadeWhileItIsFilledInIsBeneathIt -->
  <!-- test: AppUITests.aWorksheetJustOpenedHasNothingToUndoButWhatIsFilledIn -->
  <!-- test: AppUITests.whatElseHappensLeavesItOpenAndTheLineAsItWas -->
  <!-- test: AppUITests.leavingTheAppSavesTheWorksheetWithoutWhatIsAskedFor -->
  <!-- test: AppUITests.whileTheEngineLoadsTheSlotIsFilledAndTheLineWaits -->
  <!-- test: WorksheetTests.whatIsPutInPlaceIsAnyExpressionAndNothingElse -->
- The line Substitute makes shows its name and, beside it, what was put in
  place of what, as `x = 2`, which VoiceOver reads after the name; it still
  does once saved and opened again. It is drawn as an equation, not as
  `x := 2`, as it defines no name for the lines below. A name the worksheet
  defines is read in what goes in place as in any line, and the line is
  worked out again when its value changes. What goes in place goes there
  once, though it holds the name itself.
  <!-- test: WorksheetTests.theLineSaysWhatWasPutInPlaceOfWhatAndAsksTheEngineForIt -->
  <!-- test: WorksheetTests.aNameTheWorksheetDefinesIsReadInTheReplacementAsInAnyLine -->
  <!-- test: WorksheetTests.aDefinedNameWithNoValueYetOrNoneAtAllIsSaidOfTheReplacementAsOfAnyLine -->
  <!-- test: WorksheetTests.theLineIsSavedAndReopenedWithWhatWasPutInPlaceAndItsAnswer -->
  <!-- test: SymPyEngineTests.whatGoesInPlaceOfANameGoesThereOnceAndIsNotBoundByATemplate -->
- Help, opened from the toolbar's menu, says how a function is defined and called,
  with "defines f" beside the definition as its line has it, how equations are solved
  together, and what each key
  offers while it is held, as "eˣ offers e", then lists every operation of the table as its worked examples, then Plot as a plotted line, and a long press on a badge
  shows its own, on a sheet as tall as that is, which `make test-ui` opens. Each operation's
  is drawn by the views a worksheet line is drawn by: the operation's name,
  the expression, and the answer the table gives, so none waits for the
  engine. Substitute also shows what is put in place of the name, as
  `x = 2`, as the line it makes does. An answer too wide to sit beside its expression is beneath it,
  and scrolls sideways, or is on rows as in the worksheet.
  Help, Licences, each licence in it and Variables have the system's close button at
  the end of their bar, which VoiceOver reads as Close, and a drag down closes them
  too. `make test-ui` closes each by its button, and Help by a drag.
  <!-- test: AppUITests.helpSaysWhatEachHeldKeyOffers -->
  <!-- test: WorksheetTests.everyExampleOfTheTableIsShownWithItsInputAndItsResult -->
  <!-- test: WorksheetTests.piIsApproximatedToTheBadgesTenDigits -->
  <!-- test: WorksheetTests.substituteShowsWhatIsPutInPlaceOfTheName -->
  <!-- test: AppUITests.everyOperationsExampleIsDrawnByTheWorksheetsViews -->
  <!-- test: AppUITests.helpSaysWhatTheLineSays -->
  <!-- test: AppUITests.helpRenders -->
- Licences, opened from the toolbar's menu, says that Operand is licensed
  AGPL-3.0-only and where its source is, then lists each thing the app carries
  with its version: CPython, SymPy, mpmath and the maths font, and the projects
  whose code is built into CPython. Each opens its licence whole. `make test-ui`
  opens three in the app, and reads another to its end at the largest text size. A line that a licence's file broke only for its width is
  joined to the next, a table is as the file has it and scrolls sideways, and a
  row of dashes is drawn as a rule; no other word is changed. The list is written
  as the app is built, from the pinned versions, and `scripts/carried.py` fails
  the build when a licence, a package, a font or a framework is in the app and not
  in the list. What is built into CPython is found by hand (python-licences.md).
  <!-- test: AppUITests.noWordOfALicenceIsLeftOutAddedOrMoved -->
  <!-- test: AppUITests.noWordOfAnyTextIsLeftOutAddedOrMoved -->
  <!-- test: AppUITests.aLineTheFileBrokeForItsWidthIsJoinedAndOneOfItsOwnIsNot -->
  <!-- test: AppUITests.theScreenReadsTheAppsListAndEachLicenceBesideIt -->
- The app opens no network connection, as far as `scripts/check_no_network.sh`
  can see: ADR 0001 has the names it looks for in the app's Swift and the
  bridge's Python, and what it does not see. The interpreter in it has no socket
  module. <!-- gate: scripts/check_no_network.sh -->
- The app's privacy manifest, and the one the interpreter in it has beside it, say
  that no data is collected and nothing is tracked. Each of Apple's required-reason
  APIs that the app or a library in it imports has its reason, but for two that ask
  the disk's space, which the interpreter imports and nothing in the app calls;
  release.md says how that was found and what the build checks.
  <!-- gate: scripts/check_privacy.sh -->
- The app embeds CPython 3.15 with SymPy and mpmath, and its engine is
  SymPy, run by the bridge in that interpreter: in a simulator, every worked
  example gives its result through it, and a cancel stops a request that
  would run for minutes and leaves it free for the next. A screen with no
  engine says "This could not be worked out. Opening the app again may help." on a line that needs one,
  and works out whole numbers and fractions natively.
  <!-- test: SymPyEngineTests.everyExampleGivesItsResult -->
  <!-- test: SymPyEngineTests.aCancelledRequestThrowsCancelledAndTheEngineTakesTheNext -->
  <!-- test: AppUITests.withTheEngineThisBuildHasALineThatNeedsItSaysSoAndArithmeticIsWorkedOut -->
- Each module that interpreter has loaded from a file when the engine is ready
  came from bytecode the app carries, so a start of the app compiles none; the
  app's build fails where a source of Python has none, or has one made from
  another source.
  <!-- test: SymPyEngineTests.noModuleLoadedWhenTheEngineIsReadyIsFromASourceWithoutBytecode -->
- A calculation cancelled partway leaves that engine whole: in a
  simulator, after a solve, an integral, a simplify, a request for
  eigenvalues and a request for a result's other forms are each stopped
  while Python works on them, by cancels sent 10 ms to 640 ms after the
  interpreter is given the call, and after a solve is stopped by 600 cancels
  sent within 4 ms of it, every worked example still gives the table's
  result.
  <!-- test: SymPyEngineTests.everyExampleGivesItsResultAfterASolveIsCancelledPartway -->
  <!-- test: SymPyEngineTests.everyExampleGivesItsResultAfterASolveIsCancelledAtManyPointsOfItsStart -->
  <!-- test: SymPyEngineTests.everyExampleGivesItsResultAfterAnIntegralIsCancelledPartway -->
  <!-- test: SymPyEngineTests.everyExampleGivesItsResultAfterASimplifyIsCancelledPartway -->
  <!-- test: SymPyEngineTests.everyExampleGivesItsResultAfterEigenvaluesAreCancelledPartway -->
  <!-- test: SymPyEngineTests.everyExampleGivesItsResultAfterARequestForFormsIsCancelledPartway -->
- Through that engine, every worked example of the operation table gives
  the table's result, form for form, and none is skipped as unsupported;
  `x² = 4` gives both roots as a list, and an equation with no solution, or
  one every number solves, says so in a sentence. A root is checked against
  the equation as typed, so `x²/x = 0`, which SymPy cancels to `x = 0`, has
  no solution. Neither that nor every number is said of an equation false of
  some numbers and true of others: `√(x²) = x`, false of −1, says the engine
  cannot solve it. An odd root of a name is
  its real root: `∛x = −2` gives `x = −8`.
  <!-- test: SymPyEngineTests.everyExampleOfTheTableGivesItsResultThroughTheRealEngine -->
  <!-- test: SymPyEngineTests.anEquationWithSeveralRootsGivesThemAllAsAListAndOneWithNoneSaysSo -->
  <!-- test: SymPyEngineTests.anOddRootOfANameIsItsRealRoot -->
- A line is built once as the app reads its roots, and Simplify, Expand, Factor, Differentiate, Integrate,
  Substitute, Series and the other forms of a result all work on that. The app reads an odd root of a
  number below 0 as the real one, and SymPy joins the powers of one thing by rules that hold of principal
  roots alone. `∛a·⁶√a`, which is √a to SymPy and is not where a is below 0, stays as it is
  when it is simplified, expanded or factored, as does `√a/∛a`; its derivative is `∛a/(2a^(5/6))`, the
  slope of the line, and with −64 for a it is `−8·⁶√(−1)`. `√a·⁶√a` and `(√a)^(2/3)`, whose a^(2/3) and ∛a
  would be read as real roots, are `(⁶√a)⁴` and `(⁶√a)²`, and `(⁶√(−1))²`, a line of numbers alone that
  is ½ + (√3/2)i and that SymPy holds as ∛(−1), stays as it is. What is
  beside such powers is worked as it was, so `∛a·⁶√a + a + a` is `⁶√a·∛a + 2a`. Powers that read the same
  once they are joined are joined: `√a·√a` and `∛a·∛a·∛a` are a, `∛a·⁵√a` is a^(8/15), `∛(√a)` is ⁶√a,
  `∛(a³)` is a, and `∛(a² + 1)·⁶√(a² + 1)`, where nothing is below 0, is √(a² + 1). An antiderivative is
  given once its derivative, read so, is the line, on both sides of 0 for the variable and each other name
  wherever the line is real: that of `x·√(x + a)` is `2(a + x)^(5/2)/5 − 2a(a + x)^(3/2)/3`, that of `∛x` is
  `3x^(4/3)/4`, and that of `∛x·⁶√x`,
  for which SymPy has the antiderivative of √x, is `2∛x·x^(7/6)/3`. An integral of an integral is worked
  out one at a time, each antiderivative held so: `∫(∫ x·y dx) dy` is `x²y²/4`. The series of `∛(x − 1)` about 0
  starts at −1, that of `(√(a²) + x)²` has `2x·√(a²)` and not 2ax, and that of `x·√(a(x − 1))` starts at
  `√(−a)·x`: each is the line's whether a is above 0 or below it. A power SymPy makes once the line is built
  is read as the line is: with 1/3 for b, `a^b` is `∛a`, `(−8)^b` is −2 and the bth root of a with 3 for b
  is `∛a`; the series of `(x + ∛(a²))²` has
  `a^(2/3)` for its `∛(a²)`, which is that as the app reads it and is not as the principal power, and that
  of `1/(∛(x + 1) − 1)` is `3/x + 1 − 2x/9`; the cube root
  of the integral of `∛x` from −8 to 0, which is −12, is `−∛12`; and `∛((1 + i)²·i)`, of whose −2 SymPy
  tells no sign, is `−∛2`. What Simplify gives of any line is held to the line at points, by the size of the
  number however small it is: `cosh π + i·sinh π` stays as it is, where SymPy's simplify has `√2·cosh(5π/4)`,
  another number, and `∛(⁴√(eᵇ − 1))·√a` is `√a·¹²√(eᵇ − 1)`, where it has a root of −1 times
  `¹²√(1 − eᵇ)`. An odd root of what is 0 at every value, as `∛(√(x⁴) − x²)`, is expanded as any line is.
  Where an operation is known not to give the line is said among the limits below.
  <!-- test: SymPyEngineTests.simplifyingJoinsNoOddRootWithAPowerThatWouldBeReadOtherwise -->
  <!-- test: SymPyEngineTests.whatALineIsSimplifiedToIsTheLine -->
  <!-- test: SymPyEngineTests.everyOperationWorksOnALineAsTheAppReadsItsRoots -->
  <!-- test: SymPyEngineTests.aPowerSymPyMakesOnceTheLineIsBuiltIsReadAsTheLineIs -->
- A derivative is given as it is written by hand, where that is shorter to read than what the rules give: over one
  bottom, with what is on both the top and the bottom cancelled and the top collected. That of `(x + 1)/(x + 2)` is
  `1/(x + 2)²`, of `ln x/x` is `(1 − ln x)/x²`, of `sin x/(1 + cos x)` is `1/(cos x + 1)`, and of `sin⁻¹(x/2)` is
  `1/√(4 − x²)`. A bracket is multiplied out only where the whole is shorter for it, and one with nothing to cancel or
  to join is as it was: `x·eˣ + eˣ`, `x/√(x² + 1)`, `tan² x + 1`, and the three fractions of the derivative of
  `ln x + 3/x + x²`, which come from no one quotient. Where a value at which the rules' form divides by 0 is lost, the
  answer says so: the derivative of `tan⁻¹(1/x)` is `−1/(x² + 1)`, "Only where x ≠ 0". A factor that no real number
  makes 0 leaves nothing to say. The form is held at points to what the rules give. A derivative typed as a line is
  simplified as any line is, and is in this form where it is shorter: `d/dx x/(x² + 1)` is `(1 − x²)/(x² + 1)²`.
  <!-- test: SymPyEngineTests.aDerivativeIsOneQuotientWithWhatCancelsCancelled -->
  <!-- test: SymPyEngineTests.aDerivativeSaysWhichValueWhatCancelsLeavesOut -->
- The integral of a power of a bracket keeps the bracket, where that is shorter to read than what SymPy gives, whether it
  stands alone or beside a multiple of the slope of what is in it: `∫ (2x + 3)⁴ dx` is `(2x + 3)⁵/10`,
  `∫ x²(x³ + 4)⁶ dx` is `(x³ + 4)⁷/21` and `∫ (eˣ + 1)³eˣ dx` is `(eˣ + 1)⁴/4`. That its slope is the line is shown
  exactly. `∫ (ax + b)⁴ dx` is `(ax + b)⁵/(5a)`, "Only where a ≠ 0", and with 0 put for a in the line it is `b⁴x`. A letter
  that the line itself divides by is not said. A polynomial typed multiplied out, `∫ (x² + 1)³ dx`, which has no slope
  beside it, and an integral from one number to another are as they were.
  <!-- test: SymPyEngineTests.theIntegralOfAPowerOfABracketKeepsTheBracket -->
  <!-- test: SymPyEngineTests.oneWithALetterBeforeTheVariableSaysThatItIsNot0 -->
- A root of a number with a root in it is written without the outer one in every exact answer, where it can be and is no
  longer for it: `√(3 + 2√2)` is `1 + √2`, `∛(7 + 5√2)` is too, and `√(5 + 2√6) + √(5 − 2√6)` is `2√3`.
  So terms that cancel for it do: `∫ 1/(1 + sin² x) dx` from 0 to 2π is `√2·π`, and x² = 3 + 2√2 gives
  `x = −√2 − 1, x = 1 + √2`. The root found is raised to the power and is the number exactly, and the answer is held to
  what it was at points. The solutions in a list are all so written, or none is. `√(2 + √3)`, which is `(√2 + √6)/2`,
  stays, and `√(2 + √2)` has no other writing.
  <!-- test: SymPyEngineTests.aRootOfANumberWithARootIsWrittenWithoutTheOuterOne -->
  <!-- test: SymPyEngineTests.anIntegralWhoseTermsCancelForItIsGivenInOne -->
- An integral whose line is not real all the way, as a root or a logarithm of what goes below 0 is not, is held to the
  integral of the line in complex numbers along the real ones, whatever the antiderivative it is made of does between the
  ends: `∫₁ᵉ (7 − 3x)·√(6 − 5x) dx` begins with 188/375, where SymPy has −188/375 of an antiderivative whose slope is the
  line below 6/5 and minus the line above it. One of numbers alone that nothing shows, as `∫₋₃¹ ln(ln x) dx`, says "The
  answer could not be confirmed, so it is not shown." No form without i is looked for of a line that is not real, as one
  held to a hundred-thousandth of the size of the whole line can have lost a part that is small beside it: that of
  `7000000x² + ln(6 − 3x)` from 2 to 4 has 2π·i. With a letter it is held so at numbers for the letter in each stretch
  of its values between two at which something in it may break: `∫₁ᵉ ln(p − x) dx` is right for a p between 1 and e as for
  any other. Where no antiderivative is right for every value, the answer says for which it is, as that of
  `eˣ·cos x − x²/√(x² + b)` from 0 to π holds only where b·(b + π²) > 0; and where it cannot say which, as for
  `∫₀⁴ ln(x² + bx + 5) dx`, it is not given.
  A part that is less than a hundred-thousandth of the size of the whole line is not seen to be wrong: for b below −6
  `∫ ln((b − 3x)/(−3x − 1)) + eˣ dx` from −2 to b² is given 7.33i, where it is 5π/3·i beside a real part of 10²¹.
  <!-- test: SymPyEngineTests.anIntegralWhoseAntiderivativeJumpsIsTheLines -->
  <!-- test: SymPyEngineTests.anIntegralWithALetterIsRightWhereItsAntiderivativeWouldJump -->
- An integral from one number to another is held to that integral worked out in
  numbers, wherever the line is real from the one end to the other. Each other name in it is tried on both sides of 0, on four
  scales from about a hundredth of the size of the ends to sixteen times it, and where something in the line of the
  first or the second degree in the variable is 0 at a place, as at a pole, or turns there, with that place between
  the ends. SymPy takes a name for a number above 0, and gives minus the integral of `1/√(x² + a²)` where a is
  below 0: from 0 to 1 it is `sinh⁻¹(1/|a|)`. Where what SymPy gives is not the integral at a point, three others are
  held to the same points: its real part, with each logarithm of the size of what it is of; what SymPy finds for
  each term with |a| for a, where the term is the same for −a; and what an antiderivative that has the line for its
  slope on both sides comes to between the ends. One that SymPy hands back undone, as it does that of
  `√(a² − x²)`, is any of the last two that is the integral. Where none is the integral, or it is not told where the line has a pole
  and one is not held at every point, as of `(3x² + a)/(x³ + a·x + 1)` from 0 to 1, the line
  says "The answer could not be confirmed, so it is not shown." An answer so held says that it was checked at
  points. Where the numbers do not settle at one, as those of `a·sin x/x` from 0 to ∞ do not,
  what SymPy gives stands and says that it was not checked, and so does a line
  with such an integral and others that were checked, but for what Solve and Integrate check for themselves. One such
  as `a/3`, that of `a·x²` from 0 to 1, is not so held: where neither end is an infinity, nothing in the line or an
  end is divided by, and none of them nor the answer has a root, a logarithm or an absolute value in it, what is so
  for names above 0 is so for all. One with no other name in it is held to the one integral it is of, and says
  as it did that it was not checked, as nothing exact shows it: SymPy gives that of `ln x/(x + 5)` from 0 to 5 with an
  imaginary part, which the integral of a line that is real has not, and the answer is its real part.
  <!-- test: SymPyEngineTests.aDefiniteIntegralWithAnotherNameIsTheLinesWhateverTheNamesSign -->
  <!-- test: SymPyEngineTests.aDefiniteIntegralOfARealLineHasNoImaginaryPart -->
- An integral of a quotient of polynomials in the sines and cosines of one angle, or of whole multiples of it, with a
  letter in the line or for an end, is right however many turns the ends are apart. SymPy's antiderivative is in
  the tangent of half the angle, which jumps once a turn, and it takes the jumps out with the greatest whole number under
  something, which the app does not write. The one given has no jump: that of `1/(2 + cos x)` from 0 to a is
  `√3·(a − 2·tan⁻¹(sin a/(cos a + √3 + 2)))/3`. That of `1/(sin² x + a²)` from 0 to a is said to hold only where a ≠ 0.
  <!-- test: SymPyEngineTests.anIntegralOfWavesToALetterHoldsMoreThanATurnAway -->
- Where such a line has a pole, the answer says which ends have none between them: `∫₀ᵃ tan x dx` is `−ln(cos a)` only
  where −π/2 < a < π/2, and that of `(1 − cos x)/(1 + cos x)` is `2·tan(a/2) − a` only where −π < a < π. Between
  numbers with one between them, as `∫₀^{π/2} tan(5 − x) dx` has, the line says that it does not converge. What
  Substitute puts in for a letter has to meet what is said, and what Solve finds for it as well.
  <!-- test: SymPyEngineTests.anIntegralOfWavesSaysWhichEndsHaveNoPoleBetweenThem -->
- An integral with a pole between its ends whatever its letters are, or whose line is too large far off where an end is ∞,
  says that it does not converge, as do `∫₀¹ cos((x − 1/2)²)/(x − 1/2) dx`, `∫₁^∞ x²/(x² + b²) dx` and
  `∫₁^∞ (a·x + b)/(x² + 2) dx`. So does `∫₀¹ 1/(cos⁻¹ x)² dx`, whose line is as `1/(2(1 − x))` beside 1, and not
  `∫₀¹ 1/cos⁻¹ x dx`, which has a value and is refused. No answer has ∞ beside another term. `∫₀^∞ sin x/x dx` is π/2 as
  it was.
  <!-- test: SymPyEngineTests.anIntegralOverAPoleOrTooLargeFarOffDoesNotConverge -->
- One that has a pole between its ends for some values of its letters says for which it has none: `∫₀¹⁰ 1/(x − a)² dx` is
  `10/(a·(a − 10))` only where a·(a − 10) > 0, and `∫₀¹ 1/(x + a) dx` is `ln(a + 1) − ln a` only where a·(a + 1) > 0.
  Where what is over it is 0 at the same place there is no pole to say: `∫₀⁴ (x − a²)/(√x − a) dx` is `4a + 16/3` for every a.
  Where what is asked is too long to say, as of `1/(x² − a·x + 1)` from 0 to 2, it is not given.
  <!-- test: SymPyEngineTests.anIntegralWithALetterSaysWhereItHasNoPole -->
- An integral of a line that is real is given in a form that is real, with no i in it: `∫ 1/(x² + a²) dx` is
  `tan⁻¹(x/a)/a`, `∫ √(a² − x²) dx` is `a²·sin⁻¹(x/|a|)/2 + x·√(a² − x²)/2`, `∫ 1/cos x dx` is
  `ln(sin x + 1)/2 − ln(1 − sin x)/2`, `∫ 1/(x² + a² + 1) dx` is `tan⁻¹(x/√(a² + 1))/√(a² + 1)`, and
  `∫₀¹ 1/(x² + a²) dx` is `tan⁻¹(1/a)/a`. SymPy, which takes a name for any complex number, has i, a square root of
  what is never above 0 as `√(−1/(a² + 1))`, or a logarithm that is real nowhere in each, or no answer. Such a form is
  looked for only where SymPy's is one of those, or is not the line's, and is given only where it is real at each point
  tried at which the line is, on both sides of 0 for each name, and has the line for its slope there. Any other answer
  is as it was. A logarithm of a real number below 0 is let be: `∫ 1/x dx` is `ln x`, `∫ 1/(x − a) dx` is
  `ln(x − a)`, and `∫ 1/√(x² − a²) dx` is `ln(x + √(x² − a²))`, each with no real value where that is below 0. Where no
  one form is found that is real for both signs of a name, what was given is given: `∫ 1/(x² + a) dx` is written with
  `√(−1/a)`, and is not real where a is above 0.
  <!-- test: SymPyEngineTests.anIntegralOfARealLineIsWrittenWithNoI -->
- A line of numbers with an integral from one number to another in it that has no exact form the engine finds, or
  none the app can write, is given as its decimal, with ≈ before it: `∫₀¹ e^(cos x) dx` is ≈ 2.341574842, and
  `1 + ∫₀¹ √x·cos(x²) dx` is ≈ 1.580042065. The whole line is one decimal, and not a mixture of a decimal and what
  is exact. An integral whose exact form fails its check is given so too. Each such integral is worked out twice
  more, by two ways that share nothing but the stretches they are worked out in, which are between the places in
  the line where something of the first or the second degree is 0 or turns, as at a kink or the middle of a
  narrow peak, and says that it was checked at points. What the whole line comes to by the one is to be what it comes
  to by the other to the digits that are shown. Where it is not, or the two do not settle, as over a pole or where the
  line swings for ever, there is no decimal, and the line says what it did. An integral that has an
  exact form is given in it, as before. A name whose answer is such a decimal cannot be used on another line.
  <!-- test: SymPyEngineTests.aDefiniteIntegralWithNoExactFormIsGivenAsItsDecimal -->
- An integral, or a sum, that has one form for all but single values of the names in it and another at those is
  given in the first, and says beneath it which values it leaves out, as an answer of solve says where it holds:
  `∫ e^(ax) dx` is `e^(ax)/a`, "Only where a ≠ 0", `∫ xⁿ dx` is `x^(n + 1)/(n + 1)`, "Only where n ≠ −1",
  `∫ e^(ax)·sin(bx) dx` holds where a² + b² ≠ 0, and `∫₁² xᵃ dx` where a ≠ −1. What else the answer divides by is
  said with those, where it is a polynomial in the names: `∫ (ax + b)ⁿ dx` holds where a ≠ 0 and n ≠ −1. Names are
  taken for real numbers, and what is so of every one is not said: `∑ r^(3k)` from 0 to n holds where r ≠ 1, with
  no word of r² + r + 1, and `∫ eˣ·sin(ax) dx`, whose other forms are at a = ±i, has no condition. One of several
  names whose sign is not shown is said though it may always hold, as a⁴ + ab + b⁴ + 5 ≠ 0 would be.
  It is so of Integrate on a selection, of an integral typed as a line, and of a longer line
  or an operation with such an integral in it, that is worked out with every piece and says at its end which values
  are left out: `1 + ∫ e^(ax) dx`, and Expand on `(∫₀¹ e^(ax) dx)²`. With a number for the name, as a slider gives one,
  the line is worked out for that number, 0 among them. The answer has no value where it does not hold, so its curve
  over that name has a gap there. One that would have a value there is refused as before, as `a·∫ e^(ax) dx`, which is
  not e^(ax) where a is 0; so is one whose condition is on a name that a template in the line runs over, one that holds
  for a stretch of values, as `∫₀¹ aˣ dx` does where a > 0, and one with more than three such statements to make.
  <!-- test: SymPyEngineTests.anIntegralInPiecesSaysWhichValuesItLeavesOut -->
  <!-- test: SymPyEngineTests.oneThatWouldHaveAValueWhereItDoesNotHoldIsRefused -->
- An integral in pieces from one number to another, with a power that has a name in its exponent, is given only where
  what that is a power of is shown not to be 0 anywhere from the one end to the other, whatever the names are: `∫₁² xᵃ dx`
  is given, and `∫₀¹ xᵃ dx`, `∫₁ᵗ xⁿ dx` and `∫₀¹ (x + a)ⁿ dx` are refused, as each has no value at some powers.
  <!-- test: SymPyEngineTests.oneOfAPowerIsGivenOnlyWhereItIsShownToHaveNoPole -->
- A name stands on the lines below for its line's answer where that is of one case that holds always and is all
  there is, and otherwise for what was typed, never for one of several cases. So one whose answer says where it holds
  stands for what was typed: after `F := ∫ e^(ax) dx` the line `F + 1` is worked out with the integral in it and says "Only where
  a ≠ 0", as does a line that uses F through another name, and `a·F` is refused as `a·∫ e^(ax) dx` is. It is so in a
  saved worksheet opened again.
  <!-- test: WorksheetTests.aLineThatUsesSuchANameAsksWithWhatWasTypedAndSaysWhereItHolds -->
  <!-- test: WorksheetTests.aWorksheetOpenedAgainKeepsTheConditionsAndALineTypedThenAsksTheSame -->
  <!-- test: WorksheetTests.itIsSoOfAnyAnswerWithAConditionAndOfNoneWithout -->
  <!-- test: WorksheetTests.aNameStandsForAWholeAnswerOfOneCaseAndElseForWhatWasTyped -->
  <!-- test: WorksheetTests.aNameWhoseLineHasNoValueOrARoundedOneIsNotUsed -->
  <!-- test: SymPyEngineTests.aLineThatUsesANameWithAConditionSaysWhereItHoldsOrIsRefused -->
- An equation true wherever it has a value names the numbers at which, as
  typed, it has none: Solve for x on `x/x = 1` says "Every number except
  x = 0.", and on `(x² − 1)/(x² − 1) = 1` every number except x = −1 and
  x = 1. `tan⁻¹ x = tan⁻¹ x` leaves out −i and i, and `tanh⁻¹ x = tanh⁻¹ x` leaves
  out −1 and 1. VoiceOver reads the whole sentence. When those numbers cannot all be
  found, as for `tan x = tan x`, it says the engine cannot solve it.
  <!-- test: SymPyEngineTests.anEquationTrueWhereverItHasAValueNamesTheNumbersItLeavesOut -->
  <!-- test: AppUITests.theNumbersAnEquationLeavesOutAreNamedInOneSentenceOnScreenAndToVoiceOver -->
- An equation with no finite list of roots over the complex numbers is
  solved over the real numbers, and the answer says "Only the real
  solutions are listed. There may be complex ones." beneath the roots, and
  VoiceOver reads it after them: `|x| = 2` gives `x = −2, x = 2`, and
  `2ˣ = 8` gives `x = 3`. Each root is checked against the equation as typed,
  and a scan of real points finds no other. An absolute value of what holds x is
  undone by the engine's own method, as what is inside it or less that, so
  `||x| − 1| = 2` gives `x = −3, x = 3`; up to five are each taken both ways, wherever they stand, so
  `e^|x| + eˣ = 6` gives `x = ln(3 − 2√2), x = ln 3`. Of more the answer says it cannot be solved, unless they
  come apart, or no sum of them can be what it is to be. Where no absolute value
  can be what it is to be, as none is below 0, the answer is of every number:
  `(|x| − 1)⁷ = −2` has no solution, and `(x − 1)(|x| + 1) = 0` gives `x = 1` and does
  not say that only the real solutions are listed. `|x³ − ln 2| = x + 8` gives the
  real root of each of its two cubics by the formula, `|x⁴ − 2| + π|x| = 3` its two in decimals, and
  `|erf x| = ½` its two, `x ≈ 0.476936…` and less that. A solution is given however small it is:
  `|x| = 6.626·10⁻³⁴` has two. An
  equation whose list over the
  complex numbers may be short, as x is in an exponent, is solved over the real
  numbers too: `(3/2)ˣ = 9/4` gives `x = 2` and says the same.
  `eˣ = −1` says there is no real solution.
  <!-- test: SymPyEngineTests.anEquationWithNoFiniteListOverTheComplexNumbersGivesItsRealRootsAndSaysSo -->
  <!-- test: SymPyEngineTests.anAbsoluteValueIsUndoneWhereverItStandsAndHoweverSmallItIs -->
  <!-- test: AppUITests.aListOfTheRealSolutionsOnlySaysSoOnScreenAndToVoiceOver -->
  <!-- test: WorksheetTests.aResultKeepsItsRemarkAsItsOtherFormsAreTakenInAndInTheSavedForm -->
- An answer of solve says at which values of the other names it holds, where that is not at every one, as the claim on
  equations with other names below says. Where the engine's own method does not have the solutions that another of its
  ways gives, those of a polynomial or a quotient of two say it too, and any other says the names alone, or in a remark
  that a solution may be none where the equation divides by 0 or a root is negative. It is said beneath the solutions,
  before what else is said of them: "Only where" and up to eight
  statements in maths, with "and" between them, as `A/P > 0`, `a ≠ 0` or `−π/2 ≤ a ≤ π/2`; or, of a
  condition too long to read, the names it turns on, as "This holds only for some values of a and b."
  The statements come in one order whatever order they were found in, an inequality before what is not
  equal, and a file saved with another is read in that one.
  A row breaks between statements and not inside one, and a statement wider than the row, as in the
  largest text, scrolls sideways. VoiceOver reads it after the solutions, and it stays as a tap turns them
  to their decimals. A reply whose condition is no such statement, or has more than eight, is refused.
  <!-- test: AppUITests.whereAnAnswerHoldsIsBeneathItAndReadAfterItAndBeforeWhatElseIsSaid -->
  <!-- test: AppUITests.theNamesAnAnswerTurnsOnAreInOneSentenceAfterIt -->
  <!-- test: AppUITests.aRowBreaksBetweenStatementsAndNeverInOne -->
  <!-- test: AppUITests.theStatementsAreInAmber -->
  <!-- test: AppUITests.aLineSolvedSaysWhereItsAnswerHoldsAndATapToItsDecimalsKeepsThat -->
  <!-- test: WorksheetTests.itIsReadInTheWordsForItsRelationsAndNames -->
  <!-- test: WorksheetTests.aConditionWithASideThatCannotBeWrittenGivesItsNames -->
  <!-- test: EngineInterfaceTests.whatWasSavedInAnotherOrderIsReadAsWhatACaseSays -->
  <!-- test: EngineInterfaceTests.whatIsNoConditionIsRefusedByWhatIsWrongWithIt -->
  <!-- test: EngineInterfaceTests.whereAResultHoldsDecodesAndEncodesAgainUnchangedAndWhatIsNoConditionIsRefused -->
- An equation of which SymPy lists no solution is asked of a method of the engine's own before it says
  that there is none. The method reads the equation as it was typed, as a polynomial, or a quotient of two,
  in one inner piece, such as a logarithm, a root or a power of e; it solves for the piece, and undoes the
  piece only to what its function is somewhere, as `ln x` has its imaginary part above −π and at most π.
  Where it finds a solution, the answer no longer says that there is none: the solutions are given, as
  the next two claims say, or the engine says that it cannot solve the equation, as of
  `(ln x + b)⁷ = c`, which has one at values of b and c. Where it shows that there is none, that is
  said, as of `ln x + 1 = ln x`, `eˣ = 0`, `ln x = ln(x + 1)` and `sec x = 0`, and where it shows that no
  real number is one, as of `sec x = ½`, that there is no real solution is. The sign of what the two sides
  differ by can show either, as of `|x|³ + π|x| = −2`. Where nothing does, the engine says that it cannot
  solve the equation, and it is never said for no other reason than that SymPy lists none: `(ln x)⁵ + ln x = π`
  has five solutions, 3.15177… the first of them, and SymPy lists none. Nor is a list
  that SymPy gives of an equation of numbers taken on its word: it is given where the engine's own method shows as
  many, or where there can be one alone, and otherwise what the method shows is, or the engine says that it cannot
  solve the equation. So `(ln x)⁷ − (ln x)² = 1` gives seven solutions, where SymPy lists
  two, and `(x − 1)((ln x)⁵ + ln x − 3) = 0` six, where it lists 1. A number at which the equation has no
  value as typed is no solution, so `tanh(tanh⁻¹ x) = 1` has none.
  <!-- test: SymPyEngineTests.noSolutionIsNotSaidOfAnEquationThatHasOne -->
- An equation of numbers that no route of solve answers, whose answer could not be checked, or at which
  SymPy itself fails, is given the solutions of that method, where it shows that each is one and that they
  are all: `ln x + ln(x + 3) = ln 10` gives `x = 2`, and `(ln x + 1)⁷ = 2` seven, `x = e^(−1 + ⁷√2)` first
  and the others written as the roots of `x⁷ = 2` are. Where a solution comes of a root of a polynomial
  with no writing, or has more than 50 operations written exactly, each is a decimal, every digit of which
  is shown, but for a fraction among them: `(ln x)⁹ + ln x = 1` gives nine. A
  polynomial past the second degree that the equation comes to, in x itself or in a piece, has all its roots.
  With fractions for coefficients they are those solve gives of it typed alone, exact where they are so there, up
  to 50 operations: `e^(2u) + e^u = 2` with x³ + x − 1 for u gives the real root of `x³ + x = 1` by the formula for
  a cubic, and `e^(3x) + eˣ = 1` gives ln of it. With other real numbers a cubic has the roots of the formula, so
  `e^(3x) + eˣ = π` has one exact solution; where a root of it is real and the formula writes it with roots of
  numbers that are not, as each of `e^(3x) − 3eˣ + ln 2 = 0` is, and past the third degree, they are decimals:
  `(ln x)⁵ + ln x = π` gives five, and `x³ − 3x + ln 2 = 0` three. A polynomial in x² or in another power of a piece
  is solved for that power, so `x⁶ − √2·x³ = 1` is exact. The coefficients may be numbers that are not real, as they are
  of `cos 2x + sin x = √5` in e^(ix), which has no real solution. With a root that is one twice and does not
  show by factoring, it is refused. Where
  the method works on the real line the answer says that only the real solutions are listed, and where it
  shows that there is no solution it says that. A candidate that is not decided leaves the equation refused
  as it was. So does more work than is allowed, which is counted by the
  sizes of the numbers on the way and not by a clock: `(ln x + 1)¹⁰⁰ = 2` is within it and `(ln x + 1)²⁰⁰ = 2`
  is past it.
  <!-- test: SymPyEngineTests.anEquationOfNumbersThatNoRouteAnswersHasItsSolutionsGiven -->
  <!-- test: SymPyEngineTests.aCubicAnEquationComesToHasItsRoots -->
- An equation with other names in it that no route of solve answers is given the solutions of that
  method too, as a formula solved for one of its names, and says exactly at which values of the names they
  hold. `A = P(1 + r)ᵗ` gives `t = ln(A/P)/ln(1 + r)`, "Only where A/P > 0 and r + 1 > 0 and r ≠ 0". `A = P·e^(r·t)`
  gives `t = ln(A/P)/r` where A/P > 0 and r ≠ 0, `N = M·2^(t/d)` gives `t = d·ln(N/M)/ln 2` where N/M > 0 and d ≠ 0,
  `|x − a| = b` gives a − b and a + b where b ≥ 0, `sinh x = ln a` its solution where a > 0, and
  `y = tanh(ax + b)` its solution where −1 < y < 1. The names are read as real numbers. At values of them at
  which every solution listed has a value and what is said holds, the solutions listed are all there are, or
  all the real ones where the answer says that only those are listed, and each is one; and where what is said
  does not hold that is not so, but at single values at which two of the solutions are one number, as the known
  limits below say. A solution that has no value at some values of the names, as ln(A/P)/ln(1 + r)
  has none where r is 0, says that r ≠ 0 as well. What is said is worked out from the way each solution was
  found, by rules that are so at every real value, and never from values that were tried. Of two bounds of
  one thing one statement is made, as −1 < y < 1, and one that follows from another is not said. What holds
  at every real value of the names is not said either: `∛x = a` gives `x = a³`, `ln x + ln(x + a) = b` one
  solution, and `√x = a²` gives a⁴, with nothing beneath. A solution that is one at no real value of the
  names is left out: `sinh x = a` gives ln(a + √(a² + 1)) alone. Where the method shows that there is no
  solution at any real value of the names it says that, as of `eˣ = −a² − 1`. Where the solutions hold at
  different values, as √a and −√(−a) of `x·|x| = a`, or what they ask has no short writing, the answer says
  the names that it turns on: "This holds only for some values of a." An odd root of what has a name in it is
  the real one where that is below 0, on the way as in the answer, and a solution is given only where it
  reads as it was found: so `eˣ = ∛a·b` gives `x = ln(b·∛a)`, and `sinh x = ∛a·√a`, whose powers would be
  joined to one that reads otherwise where a is below 0, is refused.
  <!-- test: SymPyEngineTests.anAnswerSaysExactlyWhereItHolds -->
  <!-- test: SymPyEngineTests.anEquationWithOtherNamesThatNoRouteAnswersHasItsSolutionsGiven -->
- Where what an answer to an equation with other names says of them does not hold is a case of the answer too. `a·x = b`
  gives b/a where a ≠ 0, no solution where a = 0 and b ≠ 0, and says that every number is one where a and b are 0.
  `a·eˣ = 0` has no solution where a ≠ 0 and is solved by every number where a = 0, and `a/x = 0` by every number but 0.
  `a·x² + b·x + c = 0` has four cases, the last of them that a, b and c are 0. The value of a name at which a statement
  fails is put into the equation as it was typed, and solve is asked of that: up to three names one in another, and up to
  eight cases. Where a bound fails that the solutions are under there is none, as of `√x = a` where a < 0. No two cases
  hold together, those with one answer where a name is 0 are one, and one shown to be met by no real numbers is not
  there. What is not worked out is not passed over: the answer says that other cases are not given, as of `A = P·e^(r·t)`, which has ln(A/P)/r, no
  solution where r = 0 and A ≠ P, any number where r = 0 and A = P, and no word of A/P ≤ 0. A case that the engine
  cannot solve, that fails or that is stopped is one not given, and the others stand.
  <!-- test: SymPyEngineTests.anEquationWithOtherNamesIsAnsweredInEveryCaseOfThem -->
- An equation whose real solutions have no end gives them as families, each
  an offset plus a step times any whole number: Solve for x on `sin x = 0`
  gives `x = kπ` and says "Here k is any whole number." beneath, and
  VoiceOver reads it after the family. `cos x = 0` gives `x = π/2 + kπ`,
  `sin x = ½` gives `x = π/6 + 2kπ, x = 5π/6 + 2kπ`, `tan x = 1` gives
  `x = π/4 + kπ`, `sin 2x = 0` and `2 sin x cos x = 0` give `x = kπ/2`,
  `sin² x = 1` gives `x = π/2 + kπ`, `sin⁻¹(sin x) = 1` gives `x = 1 + 2kπ, x = −1 + π + 2kπ`,
  and `x·sin x = 0` gives `x = kπ`.
  Families whose members are shown to be evenly spaced are given as one,
  least offset first, after any root that belongs to none, as `x = 1, x = kπ`
  for `(x − 1)·sin x = 0`; families not shown to be are given apart. An
  offset SymPy writes with an inverse function is written as a multiple of π
  once it is shown to be one, so `sin 3x = cos x` gives
  `x = π/8 + kπ/2, x = π/4 + kπ`. No member is given on SymPy's word: the
  members at which the equation as typed has no value are found exactly,
  each family is tried as typed at whole numbers small, negative and large
  and at one member of each class its functions repeat over, and the real
  line is scanned for a solution that is no member.
  <!-- test: SymPyEngineTests.anEquationWhoseRealSolutionsHaveNoEndGivesThemAsFamilies -->
  <!-- test: SymPyEngineTests.aFamilySaysWhenAMemberIsLeftOutAndWhenOnlyTheRealSolutionsAreListed -->
  <!-- test: AppUITests.aFamilyOfSolutionsNamesItsWholeNumberOnScreenAndToVoiceOver -->
- A family with one member at which the equation has no value is given from
  that member, and says so: `sin x / x = 0` gives `x = kπ` and "Here k is any
  whole number except 0." An equation not shown to have no solution off the
  real line, as `sin x = cos x`, also says that only the real solutions are
  listed. One with another name in it, as `sin(ax) = 0`, one whose two sides
  cross where no family is, as `sin x = x/10`, and one whose members SymPy
  gives where it has no value, as `sin x / tan x = 0`, say the engine cannot
  solve it.
  <!-- test: SymPyEngineTests.aFamilySaysWhenAMemberIsLeftOutAndWhenOnlyTheRealSolutionsAreListed -->
  <!-- test: AppUITests.twoFamiliesAreAListAndEachRemarkSaysWhatItsWholeNumberIs -->
- The whole number of a family is a constant, and no name: no line defines
  it, puts a value in its place or takes it for a name of its own. Where the
  answer is shown it is written as the first of k, n, m, j and then the
  other small letters that no line of the worksheet uses, so with `k := 3`
  on a line, or for Solve for k on `sin k = 0`, the family reads `nπ`. The
  saved worksheet holds the constant, or, in version 10, the number the reply has. A family has no other form, so a tap
  on it shows no decimal.
  <!-- test: WorksheetTests.theLetterIsKUntilALineUsesItAndThenTheNextNoLineUses -->
  <!-- test: WorksheetTests.aLineInKHasItsFamilyShownWithAnotherLetter -->
  <!-- test: WorksheetTests.aFamilyIsSavedWithItsConstantAndItsRemarkAndAsksForNoOtherLetter -->
  <!-- test: ExpressionCoreTests.theLetterIsTheFirstOfKNMJAndThenTheAlphabetThatIsNotUsed -->
  <!-- test: ExpressionCoreTests.aFamilyIsShownWithTheLetterInPlaceOfTheConstantAndHoldsNoNameOfItsOwn -->
  <!-- test: SymPyEngineTests.aFamilyHasNoOtherFormAndAnEquationSolvedOverTheRealNumbersIsAnsweredAsItWas -->
- A limit is asked for from one side by a − or a + raised after its target,
  as it is written by hand: `x → 0⁻` is from the left and `x → 0⁺` from the
  right. It is typed as the target and then a suggestion, or the power key
  and the sign. The power key raises the sign over the operand before it, and a
  target slot that ends in such a power names the side for the whole slot,
  which reads as it would with no sign: `−2⁺`, `y + 1⁺`, `2π⁺`, `π ÷ 2⁺`
  and `−∞⁺` approach −2, y + 1, 2π, π/2 and −∞ from the right. A power
  whose exponent is a lone sign read as nothing before, so the tree and a
  saved worksheet hold the limit with no change to their form. It reads to
  a head of its own, `limit-left` or `limit-right`, is written back with the
  sign raised over the whole target, which reads to the same, and VoiceOver
  reads "the limit as x approaches negative 2 from the right of". A limit
  whose target ends otherwise is from both sides, and reads and is encoded
  as it was. Help shows the limit of `1/x` at 0 from the right, ∞, beside
  the limit of `sin x / x`.
  <!-- test: ExpressionCoreTests.aTargetWithARaisedSignReadsAsTheLimitFromThatSide -->
  <!-- test: ExpressionCoreTests.aRaisedSignAfterTheLastOperandNamesTheSideForTheWholeTarget -->
  <!-- test: AppUITests.aRaisedSignAfterANegativeOrCompoundTargetIsReadSpokenSavedAndOpenedAgain -->
  <!-- test: ExpressionCoreTests.aPowerThatIsNotARaisedSignAloneIsReadAsAPower -->
  <!-- test: ExpressionCoreTests.aLimitFromOneSideIsWrittenWithItsRaisedSignAndReadsBack -->
  <!-- test: ExpressionCoreTests.aLimitFromOneSideIsSpokenWithItsSideFromTheTreeAndFromTheStructure -->
  <!-- test: AppUITests.theTargetThenThePowerKeyThenASignTypesALimitFromThatSide -->
  <!-- test: AppUITests.aLimitFromTheRightIsOfferedLimitAndShowsItsAnswerAndIsReadAloudWithItsSide -->
  <!-- test: WorksheetTests.aLineWithALimitFromOneSideIsSavedAndOpensAgainWithItsSide -->
  <!-- test: WorksheetTests.theVariableOfALimitFromOneSideIsItsOwnAndItsTargetTakesAValue -->
  <!-- test: WorksheetTests.theLimitOperationsExamplesShowALimitFromBothSidesAndOneFromTheRight -->
- Through that engine a limit from one side is the limit on that side: of
  `1/x` at 0, ∞ from the right and −∞ from the left, where from both sides
  it still says the limit does not exist, and of `|x|/x`, 1 and −1. It is
  given only when the values of its body at three points on that side bear
  it out: a number only when the body closes in on it, an infinity only
  when the body is real there and keeps growing. So the limit of `ln x` at
  0 from the left, where `ln x` is not real and SymPy gives −∞, says the
  limit does not exist, and that of `ln √(x²)` at −1 from the left, which
  is 0 and SymPy gives as −2, says the engine could not do it. An odd root
  is the real root on the side asked for, so the limit of `1/∛x` at 0 from
  the left is −∞, and that of `∛x` at −8 from either side is −2. With another
  name in it a limit is given only when it is borne out at each of six
  numbers for the name, of both signs, and otherwise says the engine could
  not do it. At ∞ only the left is asked about, and at −∞ only the right.
  <!-- test: SymPyEngineTests.aLimitFromOneSideIsTheLimitOnThatSide -->
  <!-- test: SymPyEngineTests.aLimitWithNoValueOnItsSideSaysSoAndOneFromBothSidesIsAnsweredAsItWas -->
- A limit from both sides is given only when both sides have it, each held
  to the body's values on that side as a limit from one side is, with its
  odd roots real there: `sin x / x` at 0 gives 1, `x^(−2/3)` at 0 gives ∞,
  and `∛x` at −8 gives −2. Where the two sides are shown to differ, as for
  `1/x`, `|x|/x`, `1/∛x` and `2^(1/x)` at 0, it says the limit does not
  exist. Where a side's limit is not borne out it says the engine could not
  do it, and the other side's is not given in its place: so say `|acos x|`
  at 2, to which SymPy gives a negative number, `ln √(x²)` at −1, which is
  0, and `ln(a·x)` at 0, which rests on the sign of a. Where the body is
  real on one side of the target alone, the limit is the one from that
  side: `√x` at 0 gives 0, `ln x` at 0 gives −∞ and `1/√x` at 0 gives ∞.
  <!-- test: SymPyEngineTests.aLimitFromBothSidesIsGivenWhenBothSidesHaveItAndOtherwiseSaysWhichItIs -->
  <!-- test: SymPyEngineTests.whereTheBodyIsRealOnOneSideAloneTheLimitIsThatSides -->
- A limit towards ∞ or −∞ is held to its body's values on the way there as
  a limit from one side is, and a power of a number runs the way its base
  takes it: towards −∞, `2ˣ` gives 0, `(½)ˣ` gives ∞ and `3ˣ/2ˣ` gives 0,
  where SymPy gives ∞, 0 and ∞, and `(2ˣ − 1)/x` at 0 still gives ln 2.
  `√(x² + x) − x` towards ∞ gives ½ and `1/ln x` gives 0. A limit that is
  not borne out says the engine could not do it, as `(1 + 1/x)^(x²)`
  towards −∞ does, which goes to 0 and to which SymPy gives ∞; and so does
  one that holds another name and is not borne out at each number the name
  is given, as `ln(a·x)` towards ∞ and `ln(x + a)` towards −∞ are not.
  `ln x` towards −∞, where it is not real, says the limit does not exist.
  <!-- test: SymPyEngineTests.aPowerOfANumberRunsTheWayItsBaseTakesItAndALimitTowardsAnInfinityIsHeldToItsBody -->
  <!-- test: SymPyEngineTests.whereTheBodyIsRealOnOneSideAloneTheLimitIsThatSides -->
- A body that swings has no limit, and says so once it is shown to swing at
  points that share no step with each other: `sin(π/x)`, `0.0001·sin(1/x)`
  and `sin(1/x)/x` at 0 say the limit does not exist. So does `Γ(x)` at −1,
  whose sides differ. One that outgrows every number while it swings has ∞
  for its limit: `(2 + sin(1/x))/x²` at 0 gives ∞. A limit the body nears
  slowly is worked out far nearer the target, so `⁷√x`, `x^(1/8)` and
  `1/ln x` at 0 give 0. With another name the answer is one form whatever
  number the name is: `∛x` at a gives ∛a, and `√(a·x)` at 0 gives 0.
  <!-- test: SymPyEngineTests.aBodyThatSwingsHasNoLimitAndOneThatOutgrowsEveryNumberOrNearsItsLimitSlowlyHasIt -->
- Through it, an improper integral that diverges, an integral with no
  antiderivative, a limit whose sides disagree and a sum that diverges each
  say why in a sentence, and the series of 1/sin x about 0 is its Laurent
  series. A series is taken from both sides of 0, so that of |x|, which
  differs on the two, says there is none.
  <!-- test: SymPyEngineTests.aTemplateWithNoValueSaysWhyAndASeriesAboutAPoleIsALaurentSeries -->
- An expression in which a part, as it is built from what is typed, has no
  value has none, whatever holds the part. SymPy works with infinities as
  numbers, so that to it 6/0 is an infinity and 1 over that is 0:
  `1/(√7 + 6/0)`, `1/tan(π/2)` and `1/ln 0` say "This is not defined.",
  where each showed 0, in every operation, in a result's other forms and
  as an entry of a matrix. A part that comes out as ∞ from parts that are
  finite gives the whole no finite value: `atanh 1` says so, where it
  showed ∞, and `1/atanh 1`, where it showed 0. Substitute has no value
  where the expression typed with the replacement in place has none as it
  is built, so `1/tan x` at π/2 is not defined. ∞ that is typed is still a
  number to work with: `1/∞` is 0 and `∞ + 1` is ∞. An integral, a sum,
  a product or a limit inside an expression is worked out first, and
  where it comes to a number that is done once and it is worked with as
  that number typed is: a limit that is ∞ as ∞, so `1/lim 1/x²` at 0 is 0 and `0·lim 1/x²`
  is not defined, where it showed 0; and one that is 0 as 0, so `lim e⁻ˣ`
  at ∞ over itself is not defined, where it showed 1. One with no value
  gives the whole its own sentence, so the sum of 1/n less itself does
  not converge, where it showed 0. A limit that is the whole of what is
  asked still shows ∞. An infinity that is not real is no value: the sum
  of i·n does not converge, alone or times 0, where it showed ∞·i and 0.
  One whose value has a name in it is left as it was. Where
  one in the expression cannot be worked out, the others are left as they
  were too, and the answer is what it was. Substitute works one out with
  the replacement in place unless the replacement is a number past 20
  either way, or past 6 where its name stands inside a sum, a product or
  an integral: with 10 or 20 for x, `lim tˣ` towards ∞ less itself is not
  defined, and with 7 for a, the sum of nᵃ/2ⁿ less itself is the 0 it was.
  <!-- test: SymPyEngineTests.whatHoldsAPartWithNoValueHasNone -->
  <!-- test: SymPyEngineTests.infinityThatIsTypedOrIsALimitsAnswerIsWorkedWith -->
  <!-- test: SymPyEngineTests.whatALimitOrASumComesToIsHeldAsATypedPartIs -->
- A power or a factorial of numbers that would take long to make is refused
  before it is made. Its bits are counted, not worked out, and the bound is
  on the count: 5,000,000 for a whole number, some 1,500,000 digits, which
  takes the engine under a second, and 2,000,000 for a power that is not
  whole, as two such take seconds to add. Simplify of `1.000001^100000000`
  says "This is too large to work out." at once, where it
  did not end, and so do a power of such a power, `10000000!`,
  `Γ(1000000.5)`, and a power SymPy would make while it works, as when
  1.000001 is put for x in `x^100000000`. One under the bound is made
  whatever its size, and what is too long to read back is refused where it
  is written, as before: `5000!/4998!` is 24995000, and
  `200000!/(100000!·100000!)` is its whole number of 60,204 digits.
  Approximate of a power past the bound still gives its decimal, worked
  out in decimals alone: `1.000001^100000000` is 2.687982739×10⁴³, and
  `(1 + 10⁻⁴⁰)^(10⁴⁰)` is 2.718281828. For Approximate the bound of a
  whole power is 2,000,000 too, so `3^3000000/2^4700000` has its decimal
  at once, where the two took 16 s to divide. What is held so is a number for
  arithmetic only: a function of it, as its sine, is refused, but its
  logarithm, which is its exponent times that of its base, so
  `ln(2^82589933)` is 57246979.2. A sum with a held number in it is used
  only once its decimals show which side of 0 it is on, or, for one that
  is not real, that it is not 0: `4^3000000 − 2^6000000`, which is 0, and
  0 over it, say the engine could not do it, with i beside them or
  without, and the cube root of a held difference that is below 0 is
  real. A
  decimal is refused before it is rounded or written only where a reply
  could not hold it, past 2,000,000 digits, or where it is smaller than a
  decimal is read with, under 10⁻⁹⁹⁹⁹⁹: `e^300000` is written, of 130,289
  digits, and `e^(e^9000)`, which was not rounded in 20 s, is refused at
  once. A request that is slow for its size still, as the integral of
  `x^10000000` is, is stopped by a cancel.
  <!-- test: SymPyEngineTests.aPowerThatWouldTakeLongToMakeIsRefusedAtOnceAndItsDecimalIsGiven -->
  <!-- test: SymPyEngineTests.aRequestThatIsSlowForItsSizeIsStoppedByACancelAndTheEngineTakesTheNext -->
- Roots that have no exact form the encoded form can write, or whose exact
  form is past 50 operations long, are given as decimals, the result marked
  approximate and each decimal checked: x³ − 3x + 1 = 0 shows
  `x ≈ −1.879385242, x ≈ 0.3472963553, x ≈ 1.532088886`. Every other root
  beside them is a decimal too, but for one whose real and imaginary parts
  are shown to be rational, which is exact and checked as an exact root is:
  x⁵ + x = 2 has `x = 1` among its decimals, and (x² + 1)(x³ − 3x + 1) = 0
  has `x = −i` and `x = i`. A worksheet saved when such a root was given as
  a decimal shows it as `x ≈ 1` until it is solved again.
  Solve of a polynomial with rational coefficients, of a degree to 200, gives
  all its roots or none: one written with roots is put into the polynomial by
  exact arithmetic, and a decimal is given only where the polynomial is shown
  to have a root within half of one in its last digit, however steep it is
  there. So x¹¹ = 2 gives eleven exact roots, `x = ¹¹√2` first; xⁿ = 2 and
  xⁿ = −2 give n roots for n to 15, exact but for n = 15, where they are too long. An
  exact real root of xⁿ = −c, for n odd, is written as −ⁿ√c, so x⁷ = −2 gives
  `x = −⁷√2` first and x⁵ = −3 `x = −⁵√3`. (x + b)ⁿ = c, as typed or multiplied out,
  has the roots of xⁿ = c, each less b, and has them exactly where those are no more
  than 50 operations long: (x + 1)⁷ = 2 gives `x = −1 + ⁷√2` first, and (2x − 3)⁷ = 2
  seven too. Longer ones are decimals where c is rational, and where it is not the real
  ones alone are given. x⁴ + x = 2 gives `x = 1` and the three
  roots of x³ + x² + x + 2; and x⁶ − 4x² + 1 = 0 its six, as decimals. It says
  the engine could not do it when two roots are nearly one, as those of
  x⁴ − x³ − 8x² + 12x + 10⁻⁴² = 0 near 2 are. One of a high degree takes long:
  x¹⁰⁰ + x = 3 took 18 s on a Mac and x¹⁵⁰ = 2 took 55 s, and one past degree
  200 is solved as any other equation is and may not end in minutes.
  A quotient of two such polynomials, or a sum of them, has the roots of the
  polynomial it leaves, but for each number at which the equation as typed
  divides by 0, which is told by dividing polynomials and not from a decimal:
  (x⁷ − 2)/x = 0 gives seven exact roots, 1/(x⁵ + x) = 1 five, 1/x + x³ = 3 four
  decimals, and (x⁵ + x − 2)/(x − 1) = 0 four, without 1.
  A root of any other equation that is written with roots is shown to be one by
  the same arithmetic, with a number such as π or ln 2 as it stands: x⁷ = √2
  gives seven exact roots, `x = ¹⁴√2` first, x⁷ = π seven, `x = ⁷√π` first, and
  (x + 1)⁷ = √2 seven, `x = −1 + ¹⁴√2` first. A logarithm is taken as those of its
  primes, so x⁷ = ln 4 and x⁹ = −ln 8 have theirs, and a function undone by the one
  that undoes it: (ln x)⁷ = −2 gives seven, `x = e^(−⁷√2)` first, and so do powers of
  asinh x, asin x and atan x. A root that is a number and is not shown to be one, nor
  to be none, is given as its decimal.
  None is given at which something the equation divides by is 0, though that is
  written another way, and one number written two ways is listed once; so too of
  the roots beside a family, where sin(x)·(x − ln 4)/(x − 2·ln 2) = 0 gives `x = kπ`
  alone. An equation that divides by a number that is 0 written another way, as
  1/x + 0/(ln 4 − 2·ln 2) = 1 does, says the engine cannot solve it. A divisor
  with another name in it is not told from 0 so, but as the next claim says.
  <!-- test: SymPyEngineTests.aPowerOfXEqualToANumberGivesEveryRoot -->
  <!-- test: SymPyEngineTests.otherPolynomialsGiveEveryRoot -->
  <!-- test: SymPyEngineTests.aPowerOfXEqualToANumberThatIsNotRationalGivesEveryRootExactly -->
  <!-- test: SymPyEngineTests.theRealRootOfANegativeNumberIsWrittenWithTheRootAlone -->
  <!-- test: SymPyEngineTests.aPowerOfALinearExpressionEqualToANumberGivesEveryRootExactly -->
  <!-- test: SymPyEngineTests.aPowerThatIsOrHasALogarithmGivesEveryRootExactly -->
  <!-- test: SymPyEngineTests.anEquationWithXInADenominatorGivesEveryRootAndNoneItDividesByZeroAt -->
  <!-- test: SymPyEngineTests.theRootsOfAPolynomialAreGivenAfterASolveOfOneIsCancelled -->
  <!-- test: SymPyEngineTests.aRootWithRationalPartsIsExactBesideRootsGivenAsDecimals -->
  <!-- test: WorksheetTests.aRationalRootSavedAsADecimalIsShownRounded -->
  <!-- test: SymPyEngineTests.rootsWithNoExactFormToWriteComeAsDecimalsCheckedNumerically -->
  <!-- test: WorksheetTests.rootsGivenAsDecimalsAreAnApproximateListEachRoundedToTheDigitsShown -->
- An equation with x in a denominator and other names in it, whose two sides are
  quotients of polynomials in them all, has the roots SymPy can write of the
  polynomial it leaves, and a formula is solved for a name beneath a line:
  `a/x = 3` gives `x = a/3`, `R = V/I` solved for I gives `I = V/R`,
  `1/f = 1/u + 1/v` gives each of f, u and v, `1/x + x = a` two roots, and
  P = A/(1 + r)⁵ five for r. It may hold numbers such as π. Those roots are the
  equation's as the names are in general. Where at some values of the names one
  of them makes the equation divide by 0, the answer says which names are not to be 0,
  as the claim on equations with other names above says: `a/x = 3` holds "Only where a ≠ 0", as a/3
  is no root of it where a is 0, `R = V/I` solved for I where V ≠ 0 and R ≠ 0, and `1/f = 1/u + 1/v`
  solved for f where u ≠ 0, v ≠ 0 and u ≠ −v. So does an answer whose root as it is written has no value there, as
  `1/x = a`, whose root is 1/a where a ≠ 0, and `1/x + x = a`, which has two roots at every a, says nothing. The same is said of equations with x in no
  denominator that divide by another name, as `x/a = 3`, `R = V/I` solved for V,
  x^(a/a) = 2 and `(x − √b)/a = 0`. Where the engine's own method does not give the same roots, the
  answer says "A value that makes the equation divide by 0 is not a solution." beneath them in
  the condition's place, as of `x/√a = ⁶√a`, and VoiceOver reads it after them. It is saved
  with the answer, and stays as a tap turns the roots to their decimals; an
  answer saved without it opens without it, until the line is worked out again.
  A root of the first or second degree is given to a length of 150 operations, so
  the lens maker's formula is solved for n.
  <!-- test: SymPyEngineTests.aFormulaIsSolvedForANameBeneathALine -->
  <!-- test: SymPyEngineTests.aRootThatIsOneOverANameIsOneWhereThatIsNotZero -->
  <!-- test: AppUITests.whatIsSaidOfTheOtherNamesIsBeneathTheSolutionsAndReadAfterThem -->
  <!-- test: AppUITests.aTapOnSolutionsShowsTheirDecimalsAndTheNextTheExactOnesAgain -->
  <!-- test: WorksheetTests.whatIsSaidOfTheOtherNamesIsSavedAndAnAnswerSavedWithoutItOpensAsItWas -->
- An equation whose variable is in one power of ax + b and nowhere else, with
  another name in it, has the n roots of that power, for a formula written with the
  power as it is taught: A = P(1 + r)⁵ gives r = ⁵√(A/P) − 1 first and four more,
  and A = P(1 + r/12)¹² gives r = 12·¹²√(A/P) − 12 first and eleven more. So do
  V = 4πr³/3 for r, P = σAT⁴ for T and T² = 4π²a³/(GM) for a, and the same power
  multiplied out, to the 30th degree in all the names together. Each of the n is
  there once whether what is under the root is above 0, below it or not real, as
  every root is a number times one root: an even root is the principal one, and an
  odd root of a number below 0 is the real one. The root with that root itself comes
  first, then for an even n the one with −1 times it, so `x² = a` gives `x = √a`,
  `x = −√a`, then the others. In (b − x)² = a the first is the one written with +√,
  b + √a. A power is taken out of the root where it is whole, so `x² = −a²` gives
  `x = ia`, `x = −ia`, and where what is under an even root past √ is a number below
  0 times a whole power, as in x⁴ = −a⁴, the roots are in the order those of the
  number have. An equation of numbers alone, and one with a middle term as
  x² + bx + c = 0, have their roots in the order they had. All n are listed where n
  is no more than 200 and each root of 1 for that n, times a letter, is no more than
  50 operations long, as SymPy counts them, and so is ⁿ√ of what the power is equal
  to: for 12, 24, 36 and 60 they are, and for 120 and 360 they are not. Where that is a
  number below 0 and n is even it is each root of −1 that is to be no longer, so
  (x + b)³⁰ = −2 has all of its roots and (x + b)⁴⁰ = −2 two. Then the
  first alone is given, or the first two for an even n, where ⁿ√ of that is no more
  than 150 operations long, with "There are other solutions, which are not listed."
  beneath, but for a square, whose two are both
  given and which has no other, as k/x² = (a + b + c)³ − (d + f + g)³ does. Of
  (x + a)³⁶⁰ = b it is said though it is not so where b is 0. (x + a)⁵ = 0 has the
  one root −a. Where one can make the equation divide
  by 0 too, as r = m·³⁶⁰√(A/P) − m does in A = P(1 + r/m)³⁶⁰ where m is 0, "Only where m ≠ 0"
  is said as well. VoiceOver reads
  each after the roots, and each is saved, opened and kept at a tap as the one above
  is. A = P(1 + r)ⁿ divides by nothing, so nothing is said of P = 0, where A/P has
  no value.
  <!-- test: SymPyEngineTests.aRateIsSolvedForWithThePlainRootFirst -->
  <!-- test: SymPyEngineTests.rootsTooLongToListAreSaidToBeLeftOut -->
  <!-- test: SymPyEngineTests.aPowerThatIsToBeZeroHasOneRootThatIsConfirmed -->
  <!-- test: AppUITests.whatIsSaidOfTheOtherNamesIsBeneathTheSolutionsAndReadAfterThem -->
  <!-- test: AppUITests.aTapOnSolutionsShowsTheirDecimalsAndTheNextTheExactOnesAgain -->
  <!-- test: WorksheetTests.whatIsSaidOfTheOtherNamesIsSavedAndAnAnswerSavedWithoutItOpensAsItWas -->
- A formula is solved for a name under a square root: `√x = a` gives `x = a²`,
  T = 2π√(L/g) gives L = gT²/4π² and g = 4π²L/T², v = √(2gh) gives h = v²/2g,
  c = √(a² + b²) two roots for a, f = 1/(2π√(LC)) gives C, r = √(A/π) gives A and
  v = √(GM/r) gives r. The equation has one square root with the name in it, written
  once or more, and the name nowhere else; it says what that root is, as a quotient
  of polynomials in the other names, and what is under the root is one too. a² is a
  solution where √(a²) is a, which it is where a is 0, has a real part above 0, or is
  i times a number above 0, and at no other a. So of real names the answer says "Only where a ≥ 0" beneath the
  root: v = √(2gh) holds where v ≥ 0, f = 1/(2π√(LC)) where f > 0, and T = 2π√(L/g) solved for g where
  T > 0 and L ≠ 0. Two roots that are one with + and one with − have the one with + first, as √(c² − b²) for a.
  `√x = −a² − 1` has no solution, and `√x = −a²`, which has one where a is 0 alone, says that it cannot be solved. Where a root that solve finds another way is not shown to be one at every
  value of the names, or what it asks has no writing and is not seen both to hold and not to, as of √x = 1 + ai, it says "A value that needs
  a square root to be negative is not a solution.", or "A value that makes the equation divide by 0, or needs
  a square root to be negative, is not a solution." in the condition's place. VoiceOver reads each after the
  roots, and each is saved, opened and kept at a tap as the one above is. Where the root is to be a number, it is
  settled once for all: `√(ax) = 3` gives `x = 9/a` where a ≠ 0, and `√(ax) = −3`
  has no solution. So is one shown to be a number though it is written with a name.
  Where every number solves the equation at one value of a name and nothing does at the others, as of
  √x·(a·sin 2 + 1) = −2a·sin 1·cos 1 − 1 at a = −1/sin 2, the answer says both.
  The same is said of the roots other equations with x under a square, fourth or other
  even root had already, as of ⁴√x = b − a, which holds where −a + b ≥ 0. Nothing is said of `√x = eᵃ`,
  ⁴√x = a² and `√x = √a`, whose roots are ones at every real a at which they have a value. `√x = x − a`,
  with x outside its root too, gives its two solutions where a ≤ 0, and `x^(3/2) = a` and `√x + √a = b` theirs
  for some values of the names.
  <!-- test: SymPyEngineTests.aFormulaIsSolvedForANameUnderASquareRoot -->
  <!-- test: SymPyEngineTests.aSquareRootThatIsToBeANumberIsSettledOnceForAll -->
  <!-- test: SymPyEngineTests.aNameUnderTwoRootsIsRefusedAndOneInsideAndOutsideARootIsSolved -->
  <!-- test: AppUITests.whatIsSaidOfTheOtherNamesIsBeneathTheSolutionsAndReadAfterThem -->
  <!-- test: AppUITests.aTapOnSolutionsShowsTheirDecimalsAndTheNextTheExactOnesAgain -->
  <!-- test: WorksheetTests.whatIsSaidOfTheOtherNamesIsSavedAndAnAnswerSavedWithoutItOpensAsItWas -->
- A decimal the engine gives has no digit in it that is not right. Each
  number that a number is made of is worked out twice, to different
  digits, and again to more until the two workings agree on the digits
  given; one that two workings do not show is not used in what holds it.
  So approximate of `cosh 400.5 − sinh 400.5` gives the decimal of
  e^(−400.5), where SymPy's own 30 digits are what rounding left of terms
  that cancel; of `tanh(cosh 600 − sinh 600)`, which SymPy gives as −1,
  2.650396553·10⁻²⁶¹; of `ln(1 + 10⁻⁵⁰)`, which SymPy gives as 0, its
  decimal; and of `sin² 1.3 + cos² 1.3 − 1`, an exact 0, as it is shown to
  be 0. A number that is not told from 0 and not shown to be 0, as
  `cosh 4005 − sinh 4005`, says the engine could not do it, and is never
  said to be about 0. An infinite sum or product is worked out two ways,
  SymPy's and another, and has a decimal where the two agree: the product
  of 1 + 1/2ⁿ, of which SymPy gives 4.768461987 to any digits and which
  is 4.768462058, has none. A real number is given no imaginary part that
  rounding left. A root given as a decimal keeps an imaginary part that is
  small: the roots 1 ± √2·10⁻⁵⁰i of `x² − 2x + 1 + 2·10⁻¹⁰⁰`, beside roots
  given as decimals, are not given as 1. A number that holds a whole
  number of more than 4,300 digits, which the interpreter turns into no
  text, has its decimal as any other has: `ln(2^100000)` is 69314.71806,
  where it said the engine could not do it.
  <!-- test: SymPyEngineTests.aDecimalHasTheDigitsOfANumberWhoseTermsCancelAndAnExactZeroWhereItIsShownToBeZero -->
  <!-- test: SymPyEngineTests.aDecimalRootKeepsAnImaginaryPartThatIsSmall -->
  <!-- test: SymPyEngineTests.aNumberThatHoldsAWholeNumberTooLongForTextHasItsDecimal -->
- Where the decimals of a number show whether it is above 0 or below it,
  the engine goes by them and not by SymPy's 2 digits of the number.
  SymPy decides whether some numbers are above 0 or below it, and which of
  two is the larger, from 2 digits, and to 2 digits 0.9999999999 is 1: so
  it takes `atanh(0.9999999999)`, which is about 11.86, and
  `acosh(1.0000000001)`, about 0.000014, to be neither, and so to be 0.
  Simplify of each gives it back as it is, where it gave 0; the integral
  of `acos(0.9999999999)` is `x·acos(0.9999999999)`, where it was 0 and
  said to be checked; `acos(0.9999999999)·x = 1` has the solution
  `1/acos(0.9999999999)`, where it had none; and
  `x + acosh(1.0000000001) = x` has no solution, where it said the engine
  cannot solve it. Where the decimals show nothing, SymPy's own answer
  stands as it was, right or wrong: `√(acosh(0.3)²)` is `acosh(0.3)` as
  before, and `acosh(1 + 10⁻²⁰⁰)` is still 0. A check that SymPy
  simplifies a difference to 0 passes only where the decimals of the
  difference, at a point in its names, do not show that it is not 0; of a
  difference written past 400 operations they are not asked.
  <!-- test: SymPyEngineTests.noAnswerIsZeroBecauseSymPyTakesANumberForZero -->
- A line that has waited 300 ms on the app's clock shows a ring that turns with
  a small square in it where its answer comes, and one answered sooner never
  does. The mark has no words, and is the same while the engine loads and while
  the line is worked out. A line that waits has the room of the check mark from
  the first frame on, so none moves as the mark comes, as the engine has loaded, or
  as the check mark is the answer; an answer taller than its line still moves the
  lines. A line asked again after a slider keeps the room of the answer it had. A
  tap on the mark cancels: it takes a touch 44 points across, beside the
  button at the end of the edited line. VoiceOver says what the line waits for,
  and has Cancel as an action of the mark. The ring is still where motion
  is to be reduced, which was seen in a simulator and has no test.
  While the engine loads, whole numbers and fractions are worked out. Once it has
  loaded for 5 s, "Getting ready to work this out." is over the top of the lines, for as long
  as a line waits for it, moves none and takes no touch.
  Cancel leaves the line as it was typed, with no answer, the engine asked
  once and no answer landing after; Undo still gives back the step before.
  Touches of the mark are made by `make test-ui`, at the largest text size too.
  <!-- test: AppUITests.noLineMovesFromTheFirstFrameUntilEachIsAnsweredWithTheMarkThatItIsTheSame -->
  <!-- test: AppUITests.aLineAskedAgainIsAsTallWhileItShowsThatItWaits -->
  <!-- test: AppUITests.theMarkOfALineCancelsIt -->
  <!-- test: AppUITests.aLoadOfFiveSecondsIsSaidInWordsUntilItEndsOrNoLineWaitsForIt -->
  <!-- test: AppUITests.aLoadThatEndsSoonerIsNotMeasuredFurther -->
  <!-- test: AppUITests.aSlowLineShowsItIsWorkingAfterTheDelayAndCancelLeavesItAsTyped -->
  <!-- test: AppUITests.aLineAnsweredWithinTheDelayNeverShowsItIsWorking -->
  <!-- test: AppUITests.whileTheEngineLoadsALineThatNeedsItSaysSoAndArithmeticIsWorkedOut -->
  <!-- test: AppUITests.aLineCancelledWhileTheEngineLoadsIsNeverAsked -->
  <!-- test: AppUITests.theScreenRendersWithALineThatIsWorking -->
- At launch the worksheet saved last is read, in a signpost interval
  named `Read worksheet` within one named `First frame`, and drawn with the
  engine's answers it stored before the engine is asked anything; what it
  waits for is worked out once it is on screen. The keypad edits its last
  line. A sentence about its file is the first row of the lines until it is
  dismissed. While the latest save has failed, a sentence says so above the
  list of lines and outside what it scrolls, so it is on screen wherever the
  lines are scrolled to, with the graph and without it. Nothing dismisses
  it, and it goes when a save succeeds. VoiceOver is told of it as it comes,
  and of another that takes its place, in an announcement made at once.
  Where it would leave the lines too little room, as in the largest text on
  a closed phone, its words are drawn smaller, down to half their size,
  before any is left out. It grows with the text to the second of the largest
  sizes. `make test-ui` has a save fail in a simulator of a
  closed phone, upright, and finds the sentence on screen above lines that
  were dragged down; that it is said aloud was not heard, and it was not
  seen on a phone on its side or opened, nor in the largest text by a test.
  Every
  change and every answer is given to be saved, in order, and what was
  saved opens as the same lines with the same answers. A line cancelled
  is not saved as cancelled, so the next launch asks it again; until the
  engine has loaded, VoiceOver says of it that the engine is loading.
  <!-- test: AppUITests.aRelaunchDrawsTheSameLinesWithTheirStoredAnswersBeforeTheEngineIsAsked -->
  <!-- test: AppUITests.aRelaunchWhileTheEngineLoadsSaysSoOfAWaitingLineAndAsksAStoppedLineAgain -->
  <!-- test: AppUITests.aWorksheetWithNoLineIsOpenedWithAnEmptyOne -->
  <!-- test: AppUITests.whatIsSaidOfTheFileIsShownUntilDismissedAndOfSavingWhileItFails -->
  <!-- test: AppUITests.voiceOverIsToldOfAFailedSaveAsItIsSaidAndOfAnotherThatTakesItsPlace -->
  <!-- test: AppUITests.saveNowReachesTheStoreAfterTheChangesBeforeIt -->
- A debug build also writes four of its signposted intervals to the app's log,
  each as it ends: `First frame`, `Engine ready`, each `Redraw` of the graph
  and each `Sample curve`. The line is `interval <name> <milliseconds> ms`,
  with the name as the signpost has it and the time it took on the clock it
  began on, in milliseconds with three decimals, which are its whole
  microseconds. It is written once the signpost interval has ended, so
  writing it is in no interval. Where none is written no clock is read, and
  a release build writes none. `make phone-readings LOG=<file>` reads the
  app's console from a file, and gives for each name how many there were,
  their median, their 95th percentile and the longest, and which of
  `First frame` and `Engine ready` ended first; `make selftest` runs it on
  lines of a simulator's console, kept in `fixtures/phone-readings.log`. The
  console of an app started in a simulator was read so, and a phone's has
  not been. `Read worksheet` and `Sample plane` are signposts alone.
  <!-- test: IntervalsTests.anIntervalIsWrittenAsItEndsWithItsNameAndHowLongItTook -->
  <!-- test: IntervalsTests.aClockGivenAsAnyClockTimesTheInterval -->
  <!-- test: IntervalsTests.theMillisecondsHaveThreeDecimalsWhichAreTheWholeMicroseconds -->
  <!-- test: IntervalsTests.whereNothingIsWrittenNoClockIsRead -->
  <!-- test: IntervalsTests.whereALineIsWrittenTheClockIsReadAsTheIntervalBeginsAndAsItEnds -->
- A tap on solutions of which one or more is a number with a real or an
  imaginary part that is not rational shows the decimal of each of those,
  and the next tap the exact ones again:
  `x² = 2` gives `x = −√2, x = √2`, then `x ≈ −1.414213562, x ≈ 1.414213562`,
  and `x³ − 2x = 0` has `x = 0` between them in both. One solution alone
  turns as a list does. The decimals are worked out as any is, with no digit
  that is not right. A solution that is rational, that holds a letter, whose
  real and imaginary parts are both rational, as i or the (1 + i)(2 + i)/5
  of (2 − i)x = 1 + i, or whose digits are not
  shown stays as it is, and a tap on solutions that all do, or that hold a
  family, changes nothing. Nor does one on the numbers an equation leaves
  out, as in "Every number except x = √2.", which are not asked about.
  Solutions saved before they had decimals open as they were, and a tap on
  them asks.
  <!-- test: AppUITests.aTapOnSolutionsShowsTheirDecimalsAndTheNextTheExactOnesAgain -->
  <!-- test: SymPyEngineTests.eachSolutionThatIsNotRationalHasItsDecimalAndTheOthersStayAsTheyAre -->
  <!-- test: SymPyEngineTests.solutionsThatAreRationalOrHoldALetterHaveNoOtherForm -->
  <!-- test: SymPyEngineTests.solutionsHaveTheirDecimalsAfterASolveIsCancelled -->
  <!-- test: WorksheetTests.whatIsLeftOutOfEveryNumberAndACancelledSolveAskForNoDecimals -->
  <!-- test: WorksheetTests.solutionsSavedBeforeTheyHadDecimalsOpenAsTheyWere -->
  <!-- test: WorksheetTests.solutionsWithTheirDecimalsAreSavedInTheVersionTheyWere -->
- The app makes the session that holds the open worksheet once, as it
  starts, and no change in the worksheet draws the window around it again.
  <!-- test: AppUITests.whatChangesInTheWorksheetDoesNotDrawWhatIsAroundItAgain -->
  <!-- test: AppUITests.theScreenRendersWithASentenceAboutItsFile -->
- A result from the engine comes in its first form alone, exact unless it
  was asked to approximate. A tap on it, or none for a number that says only the
  line again, asks the engine, once, for its other
  forms, from that form alone: its decimal where it is a number whose real
  and imaginary parts are not both shown to be rational, as those of i and
  1 + i are, then its factored and its expanded forms where each differs;
  they are taken in, with no step to undo, only while the line still holds
  that result, and the tap lands on the second. They are given to be saved,
  so the next launch has them. A second tap while they are on their way asks
  nothing. A request for a result, from any line, supersedes one for forms,
  so a slow one never holds the engine up; asking that ends with no reply
  leaves the answer as it was, and the next tap asks again, as does one once
  the same answer is given again without them, by Undo or typed again. A
  reply with no other form, or that writes the first another way, as for the
  derivative of `acos(x/2)`, leaves the answer as it was, and no later tap
  on it asks. Through the real engine, `x² − 1` gives
  `(x − 1)(x + 1)` and `2√2` its decimal, and a slow request for forms
  stops at a cancel.
  <!-- test: SymPyEngineTests.aNumberWithRationalPartsHasNoFormThatIsMarkedApproximate -->
  <!-- test: WorksheetTests.onlyAnExactResultTheEngineGaveAloneAsksForItsOtherForms -->
  <!-- test: WorksheetTests.theFormsAreTakenInAfterTheFirstAndMakeNoStepToUndo -->
  <!-- test: WorksheetTests.formsForAnotherQuestionOrAnotherFirstFormAreSetAside -->
  <!-- test: WorksheetTests.theTapThatAskedForTheFormsLandsOnTheSecond -->
  <!-- test: AppUITests.aTapOnAResultGivenAloneAsksForItsFormsAndTurnsToTheNext -->
  <!-- test: AppUITests.aSecondTapWhileTheFormsAreOnTheirWayAsksNothing -->
  <!-- test: AppUITests.formsThatDoNotComeLeaveTheAnswerAndTheNextTapAsksAgain -->
  <!-- test: AppUITests.theFormsTakenInAreSavedAndTheNextLaunchTurnsToThemWithoutAsking -->
  <!-- test: AppUITests.aResultUndoGivesBackWithoutItsFormsAsksForThemAgain -->
  <!-- test: AppUITests.twoLinesWithTheSameResultEachTakeItsForms -->
  <!-- test: AppUITests.anAnswerTypedAgainAsksForItsFormsAgain -->
  <!-- test: AppUITests.formsThatComeOnceTheLineHasChangedAreSetAside -->
  <!-- test: AppUITests.aReplyWithNoFormToTakeInLeavesTheAnswerAndIsNotAskedForAgain -->
  <!-- test: AppUITests.aSlowRequestForFormsGivesWayToAnotherLinesAndTheNextTapAsksAgain -->
  <!-- test: SymPyEngineTests.everyRequestForOtherFormsGivesItsFormsThroughTheRealEngine -->
  <!-- test: SymPyEngineTests.aRequestForOtherFormsThatIsCancelledStopsAndTheEngineTakesTheNext -->
- Through the real engine, a singular matrix's inverse says "This matrix
  has no inverse.", the determinant of one that is not square says "This
  needs a square matrix.", two matrices multiply, and a sum of matrices of
  different sizes says "The sizes of these matrices do not fit together."
  Eigenvalues are checked as roots are, and a result of eigenvalues that
  says it was not checked is not given.
  <!-- test: SymPyEngineTests.aMatrixThatDoesNotAllowAnOperationSaysWhyAndMatricesMultiply -->
  <!-- test: WorksheetTests.eigenvaluesTheEngineDidNotCheckAreNotGiven -->
- A singular matrix whose determinant SymPy cannot simplify to zero, as
  `[[atan 1 + atan 2 + atan 3, π], [1, 1]]`, is given no inverse and is not
  row reduced: "This could not be worked out." No pivot is used until it is
  shown not to be zero.
  <!-- test: SymPyEngineTests.aSingularMatrixWhoseZeroIsHiddenHasNoInverseAndNoReduction -->
- With nothing selected and the cursor in a matrix, the button at the line's end
  shows Add row, Add column, Remove row and Remove column, those that can be
  made, and last Select line. They stay for the next edit, and go as the cursor
  moves or at a second tap on the button. A tap makes one: from the matrix key,
  Add row and Add column give a 3×3, filled cell by cell with next-slot. Each
  edit is a change to the worksheet's line.
  <!-- test: AppUITests.aThreeByThreeIsBuiltByTouchAndFilledCellByCell -->
  <!-- test: AppUITests.theMatrixEditsAreShownOnceTheButtonAsksAndUntilTheCursorMoves -->
  <!-- test: AppUITests.aSelectionHidesTheMatrixEditsAndOneNotOfferedIsNotMade -->
  <!-- test: AppUITests.aMatrixEditIsAChangeToTheWorksheetsLine -->
- With nothing selected and the cursor in an empty slot, the bubble beside
  the line shows that slot's suggestions by itself, and a tap on one types it
  there: on ∫ y² d□, one tap on `y` fills the variable slot.
  <!-- test: AppUITests.aSlotsSuggestionsComeByThemselvesAndAMatrixsEditsWhenAskedForWithTheWholeLineLast -->
  <!-- test: AppUITests.oneTapOnASuggestionFillsAnIntegralsVariableSlot -->
  <!-- test: AppUITests.aLimitOfIntegrationIsOfferedZeroOneAndInfinityAndTakesOne -->
  <!-- test: AppUITests.aSumToInfinityAndALimitFromTheRightAreFilledByTaps -->
  <!-- test: AppUITests.aSuggestionOfTwoAtomsIsOneStepOfUndo -->
  <!-- test: AppUITests.aSelectionHidesTheSuggestionsAndOneNotOfferedIsNotTyped -->

## Known limits

What the app does not yet do well, each for a change of its own. The saved
worksheet is read on the main actor at launch, before the first frame, so a
file near the 32,000,000 bytes a saved worksheet may take holds the first
frame up for as long as the reading takes. That time has not been measured on
a phone.

No key types a Greek letter, though a name may hold one, or a name of more
than one letter. After f(x) = d/dx x², f(2) is refused: in a function with a
derivative or an indefinite integral by its parameter, nothing can go in
place of that parameter, and f(x) itself is refused once x has a value. A
parameter in the limits or the body of a definite integral is not affected.
VoiceOver reads a line with a call part by part, as a
name and brackets, and not as f of 2.

Neither an equation nor a function's definition is worked out, so
`y = d/dx x²` and `f(x) = d/dx x²` are not offered Plot. The derivative
typed on a line of its own is, as each says if it was plotted before.
<!-- test: WorksheetTests.aLineThatHoldsATemplateAndHasNoAnswerInOneNameIsNotOfferedPlot -->

What the engine does not yet do, or does wrongly, that a test does not
hold. None of it is a claim; each sentence here is true today and is to
leave this section in the change that makes it untrue.

A derivative is not always as short as by hand. That of xⁿ is n·xⁿ/x; that of sin⁻¹(x/a) keeps x²/a² under its root,
as √(a²) is a on one side of 0 alone; and a sum is not seen to have a factor in a root of another sum, as x² − 1 has in
√(x + 3) − 2. One that would leave out more than three values, or one that is long to say, is given as the rules give
it. A derivative typed in a longer line, as 1 + d/dx x/(x² + 1), is simplified with the rest and may have its bracket
multiplied out. Simplify, which a typed derivative goes through, says nothing of a value that it cancels, as it says
nothing of x in x/x.

The integral of a power of a bracket keeps the bracket only where it is the whole line: in a longer line, as
1 + ∫ (2x + 3)⁴ dx, it is multiplied out. So is (tan x + 1)³/cos² x, whose slope is not seen to be there, and a
line with more than three letters to say something of. That of (2x + 3)⁻² is −1/(4x + 6), which is as short as with the bracket.

A root in a root is not always seen to have a writing without: one past the square root is looked for only of a
number of two terms, each a rational number or a square root. One that is longer without stays, as `√(4 + 3√2)`, which
is `⁴√2·(1 + √2)`. So does a logarithm of one, as `ln(3 + 2√2)`, which is `2·ln(1 + √2)`,
and a root with a name in it, as `√(x + 2√(x − 1))`. In a condition an answer is given under it stays as well.

Points marked on a curve are not all of them, and nothing says that some are
missing. One the engine cannot prove is left out: a root at which the curve's
domain ends that is not rational, as those of √(2 − x²) are not; one at which
the curve touches 0 is marked as a turning point alone where it is not rational
and solve has no exact form for it; a turning point as flat as that of
(3x − 1)⁴; one at which two corners meet that is not rational; and a root at
which the curve only touches 0, or ends, that is not shown to be in no stretch
along which it is 0: one of a power whose base and exponent both hold the
variable, as that of x^x − 1 at 0, one with another corner within about 10⁻³⁰
of it, and some of powers and absolute values one inside another. A root the
curve has on its own, with no value on either side, as √(−x²) has at 0, is
marked as any other. Two points closer than 30 digits tell apart are marked as
one. Two curves that touch and do not cross at a number that is not rational are
not marked there, and two that are the same may not be said to be. Where two
meet may be marked with the one named first and not with the other. Some are
left out where there are too many in one place, as those of sin(1/x) near 0, or
where the expression is long. That a span holds one point, and has a value
throughout, is worked out in doubles, and rests on the functions of the
system's math library (sin, cos, tan and their inverses, sinh, cosh, tanh and
theirs, e to a power, ln, log and a power that is not whole) being out by no
more than about eight units in the last place, which is not proved.

Solve refuses many equations of the kinds it is to answer, and answers some
wrongly. Of 1,490 drawn at random from the class
[ADR 0012](adr/0012-solve-is-one-method-with-rows.md) gives, 23 % were refused at #498, 15 % of those
with numbers alone and 35 % of those with other names, and five had a wrong
answer. (ln(b·tanh⁻¹x + ln 2))³ + k·ln(b·tanh⁻¹x + ln 2) = −8
gives three values of b, of which one is none at some k. (eˣ − 2)/((x + q)/p)^(−1/2) = 0 gives −x for q, where it
divides by 0.

An equation whose real roots are families says it cannot be solved when
it holds another name, as sin(ax) = 0, or an absolute value, as
|sin x| = ½; when more than one member has no value, as for
sin x / (x(x − π)) = 0, or one has none and there is more than one family;
and when x is under a function other than as a real multiple of it, as in
sin(x²) = 0. Its complex solutions are not listed: where it is not shown
to have none, the answer says only the real ones are. One in which x is
also outside sin, cos, tan, cot, sec and csc, as x·sin x = 0, or under them
at rates that are in no ratio of whole numbers, as sin x · sin(√2·x) = 0,
does not repeat, and is scanned for a solution no family holds only as far
as the scan reaches. Families are joined only where they are shown to be
evenly spaced, so an answer can list more families than it needs:
sin 6x · tan(x/2 + π/4) = 0 lists four. The whole number of a family is shown as a letter no line
uses, and a letter typed later moves it. An equation with no finite list of
roots over the complex numbers says it cannot be solved when it has a part
the engine cannot tell is real at every real x, as |√x| = 2 and
(−2)ˣ = 4 have, or a root of x in it that the engine's own method does not undo, as
2^(√x·√x) = 1/8 has, which SymPy's real solver can list short, and when it has a real root that a scan
of real points finds and the solver does not
list. An answer to an equation with other names says in many of them that other cases are not given.
A part that is 0 where no name in it is found by the others, as a² + b² or sin a, has no case where it is 0; and where a
bound fails that is of a quotient, as A/P > 0, or that the equation is read by, as a > 0 in aˣ = b, what is so there is
not told. Of |x| = b where b < 0, and of tanh x = a where a = −1, it says that there is no real solution, where there is
none at all. In a product a part that is 0 at every number is not seen: (|2x| − 2|x| + b)(x − 1) = 0 gives x = 1 for
only some values of b, and does not say that every number solves it at b = 0. It does not say where a power with a name in
its exponent has no value, or Γ or a factorial of a name: T = a·rⁿ⁻¹ solved for T is given with nothing said of r, and
has none where r is 0 and n is below 1. Where a name that is 0 makes that a power of 0, as r = −1 does in M = Pr/(1 − (1 + r)⁻ⁿ), what is so there is
said not to be given.
What an answer says of the names can leave out a single value of one at which two of its solutions are the
same number: `||x| − b| = 2` gives ±(b − 2) and ±(b + 2), "Only where b ≥ 2", and where b is 0 those are −2 and 2,
which solve it too. What is said there is too little and never false, and other cases are said not to be given. What an answer says of the names is said of real ones: x = a² is
no solution of √x = a at some a that are not real either, as −1 + i and −i, and the
words do not say so. √x + √(x + a) = b, with x under two different roots,
says that it cannot be solved. An equation with x in a denominator and other
names in it says it
cannot be solved where the polynomial it leaves has a factor of the third degree
or more, no power of ax + b equal to something, whose roots SymPy does not write in
50 operations, as a/x + x⁴ = 1 has, or
one of the first or second whose roots or coefficients are past 150, as
(a + b + c)⁶/x + x = (a + d)⁶ has, or where it is longer than 200 terms or past the degree 30.
What a sum, a product, an integral, a derivative or a limit divides by, where that
is not in what it comes to, is not seen: x = Σ a/a from 1 to 3 gives 3 and says
nothing of a. With n another name, A = P(1 + r)ⁿ for r says that it cannot be solved.
An equation with other names whose solutions are ones at no values of them that the engine draws is
refused, though each says what it asks: it draws three at a time, sixty times, out to 2²⁸ either way, and some a
little to each side of the end of a bound, so eˣ = 1 + ai is, whose one solution asks that a is 0, and √x = −(a − 1)²,
whose one asks that a is 1. So is one whose solutions
are found divided by a name, and are left with none that is shown to be none. Two solutions that are one number where what is said holds are both listed where nothing shows that they
are: (eˣ − a)(e^(2x) − a²) = 0 gives ln a and ln(a²)/2. Of values at which what is said does not hold, two
kinds have the solutions all the same, and nothing says so: where two of those listed are one number, as of
(√x − a)² = 4, which says a ≥ 2 and has 4 alone where a is 0; and where a base is below 0, as
A = P(1 + r)ᵗ with A = P has t = 0 whatever r is, and |7cʸ + q| = 6 can have a solution for y that is not
listed. An equation that a route of solve answers and the engine's method declines has its answer with
the names alone, for only some values of them, or a remark that names none, and not which values those are:
sin⁻¹(ax) = sin⁻¹a gives 1, and every number solves it where a is 0; and (sinh⁻¹x)³ = b² + 1 gives three, of which two
are none where b is 5. It says so too of some that hold at every value, as nothing shows that they do.
An answer says the names alone in many cases in which
its condition has a writing: √x + √(x − p) = 7 does, whose solution holds where −49 ≤ p ≤ 49. A long list of
solutions with names takes seconds, and the method gives none past thirty but of one whole power of ax + b: the thirty
of (x² + ax + b)¹⁵ = c took it about three on a Mac. The app reads an odd root of a number below 0 as the real one, and SymPy joins two powers of
one thing by a rule that holds of principal roots alone: ∛a·√a is a^(5/6) to it. The engine's method
keeps an odd root of a name apart from every other power, and refuses the equation where a solution, as
it is to be written, would not be read as it was found: x² = ∛a is refused, as SymPy writes the square
root of ∛a as ⁶√a, and so are sinh(x − a)⁶ = b, whose solutions hold the square of ⁶√b, which it writes
as ∛b, and eˣ = √a·⁶√a, whose a^(2/3) would be read as the square of the real root. A route of solve is
not held to that: x/√a = ⁶√a gives a^(2/3), which is no solution where a is below 0. Every other
operation works on a line built as the app reads it, and what it gives can be longer than it need be. A
power is joined with an odd root only by a rule that holds whatever the names are: `√(⁵√(a/2))·√a·a⁴`
keeps `√(⁵√a)·a^(9/2)`, though it is a number times a^(23/5) at every a, which shows only once a is taken
above 0 and below it in turn. What is not shown never to be below 0 is read as though it may be, by
SymPy's own showing and the engine's statements of sign and no more, and a power of SymPy's own that the
app would read as a real root is written as a power of a root of twice the index wherever it stands, the
magnitude of a^(5/3) as `|(⁶√a)¹⁰|`: so `⁶√(a³)·⁵√a/(a·|a|^(5/3))` is simplified to
`⁶√(a³)/(a^(4/5)·|(⁶√a)¹⁰|)`. An antiderivative is asked of SymPy with each odd root as its own
power, and is given only once its derivative is the line. Where SymPy's is of another line, each term is
asked by itself, and is given where SymPy's is the term times a quotient of polynomials and the sum's
derivative is shown to be the line exactly, at no points: what that does not reach, as `(∛x·√x + 1)²`, says
the answer could not be confirmed, though it has an antiderivative, and takes longer to say so than the
wrong answer took. Of any other line SymPy's
antiderivative may be right on one side of 0 alone, as the one it has of `√(x + a)/x²`, whose slope is minus
the line where x is below 0. Where it is not the line's on each side, one is worked out from the root itself,
and is given if it is the line's: this reaches a line whose every root with the variable in it is of one
c·xᵏ + d. Where that does not do, what SymPy finds for names that are real numbers is tried, and where none of
that is the line's, as for `x²·√(x² − a²)` and `√(a·x² + b)`, the answer could not be confirmed. An
antiderivative with i in it, or with a root of what is never above 0, or real nowhere, is given where no real
form is found, as that of `1/(1 + a²·cos²x)` is; and an integral to ∞ is as SymPy has it where what a real one comes to there is not told,
as that of `1/(x² + a·x + a²)` from 1 is written with i. An antiderivative is held to its line on both sides of 0 only where the line is real: that of
`⁷√(x + 1)·(x + 1)^(3/2)` is `14(x + 1)^(37/14)/37`, whose slope is not the line where x is below −1 and
neither is real. Substitute reads a power again once a value is in its exponent, but not two that SymPy
joined as the line was built: with 1/3 for b, `a^b·a^(b/2)` is √a and with 2/3 `(√a)^b` is ∛a, neither of
which is the line with the value in it where a is below 0. A series of a line with no power to a fraction
whose denominator is odd, and no root or absolute value of another name, is SymPy's own. One with an even
root of what may be below 0 at 0 and has an i in it beside the variable, as `√(a + i·x)`, says there is no
series, though it has one where a is above 0, and so does one with an absolute value of what is not real
beside 0, as `|a + i·x|`. Two powers with a name in their exponent are joined as SymPy joins them: `1/(a^b +
x)²` has `1/a^(2b)` for its first term, which with 1/6 for b is 1/∛a, and not the line where a is below 0. A
series such as that of `√(b + √a·x)`, where the i is hidden in √a, holds on one side of 0 only where a and b
are below 0. A series of an inverse function about what is i times a number past 1, as of `tan⁻¹(√(−a) + x)`
where a is above 1, is that of one side of 0. What Simplify would make of a line, where it is not the line at a point, is
not given, and the line as it is read is, not made shorter: `cosh π + i·sinh π` comes back as typed, and
`∛(⁴√(eᵇ − 1))·√a` with its two roots joined and no more. With letters that is held at points and not shown.
What Expand and Factor give is not held to the line. Where what is under an odd root is 0 at every value and
SymPy
does not make it 0, as in `∛(√(x⁴) − x²)`, it stays under the root. A limit, a sum, a product and an
integral from one number to another are worked out as SymPy builds their powers, each as it was: the limit
of `∛x·⁶√x` at −8 is still that of √x, 2√2·i, the integral of it from −1 to 0 is 2i/3, and the sum of
`∛(a·n)·⁶√(a·n)` for n from 1 to 2 is (1 + √2)·√a.
Solve's routes, the eigenvalues of a matrix, the points marked on a curve and where two curves meet read
a line as SymPy builds it too. A matrix to a fraction is SymPy's own power of it and is written so: the
cube root of `[[a, 0], [0, b]]` has (⁶√a)² and (⁶√b)², where it had ∛a and ∛b. Partial fractions leave a
quotient whole that has an odd root and an even root of one name among its numbers, as
`(2x + ∛a·⁶√a)/((x − 1)(x + 1))`. Where SymPy fails at a line with an odd root in it, or gives what has no writing, as it does of
`∛a·⁶√a·0^(−a)`, simplify, expand and factor give the line as it was typed, and nothing of it is worked.
What may be below 0 is asked of each odd root as a line is built, by a proof and no trial, so a line
full of odd roots takes longer to expand, factor or substitute into than it did. Of 1,660 lines drawn to be
all roots and powers of names, on a Mac, the least of four passes, one took 1.5 thousandths of a second to
expand where it took 1.0, 2.1 to factor where it took 1.3, and 2.5 to substitute into where it took 1.6;
one took 2.6 to differentiate where it took 3.4, and 6.7 to simplify where it took 11.8, as it is built
once. A line with no power to a fraction but a square root takes what it did, to within what one timing
differs from the next, but to substitute into, which took 0.04 to 0.09 thousandths longer.
Where a route of solve lists only the
real solutions, or the numbers an equation leaves out, that alone is said, and not that the
equation divides by another name or needs a square root to be negative:
(x/x)·(a/a) = 1 says every number except x = 0, and nothing of a. An equation
true wherever it has a value whose exceptions depend on another name's being
0, as a·x/(a·x) = 1, or have no exact form, as
1/(x³ − 3x + 1) = 1/(x³ − 3x + 1), says it cannot be solved; x/a = x/a says
every number, with no word that a must not be 0. One false only of some, as
√(x²) = x, says it cannot be solved rather than which numbers solve it. When
one root has no exact form to give, every root is
given as a decimal but those whose real and imaginary parts are rational, as
½ is for (x − ½)(x⁵ − x + 1) = 0, so ±√2 are decimals for
(x² − 2)(x³ − 3x + 1) = 0. A number has no decimal,
and the engine says it could not do it, when its digits are not shown in
workings of up to 3,200 digits, as those of e^(−4005) written as
cosh 4005 − sinh 4005 are not; when it holds a function that is slow to
work out, as the gamma function is, and its digits are not shown in
workings of up to 400, or fewer where it holds several; or when the two
workings of an integral, a sum or a product worked out numerically do not
show 15 digits, as those of ∫₀¹ xˣ·sin(1/x) dx and of the sum of sin n/n²
do not.
A line that is given as the decimal of an integral with no exact form
waits until SymPy's search for one has failed, which takes from a few
hundredths of a second to more than a minute: 3 to 5 s for
`∫₀¹ e^(cos x) dx` on a Mac. The size of that search does not tell which
will fail: that for `∫₁² x⁶·e^(x²) dx`, which has an exact form, is larger.
Such a decimal has 15 digits or a few more, and is held to its second working at points
alone: a peak that is not at a place read off the line, and is narrower
than the parts it is worked out in, is seen by neither. A line whose value is
what two large numbers leave of each other has no decimal, as
`∫₂⁴ sin x·e^(−10000·sin²x) dx`, which is 2.897·10⁻²⁴⁹², and nor has one with a
kink or a root at a place that is not read off it, as |cos x − x| has, or one
that adds an integral and takes it away again. Only a line itself,
or Simplify, is given so: Expand, Factor and Substitute refuse such an
integral, as does a line with a name in it or with a sum, a product or a
limit beside it, and Approximate, which works the integral out in one
stretch, can refuse one with a kink that the line itself gives. A decimal has fewer than the 30 digits the engine gives where
fewer are shown, and no fewer than 15. What shows a decimal's digits is
no proof: an integral worked out numerically is no better than the points
it is worked out at, and a sum no better than the two ways it is worked out
by, which are held to no wider a margin than two workings of one way are.
Both sum short one whose terms run out and come back much later: the sum of
1/2ⁿ + 1000ⁿ·ln(n + 2)/(n!·e¹⁰⁰⁰), which is 8.909…, is given as 2. A sum
or a product of which SymPy's own working holds no digit has no decimal,
though the other way has it right: Σ (√(n⁴ + 1) − n²), and every product
whose terms run out, as ∏(1 + 1/2ⁿ). And an imaginary part that every
working makes exactly 0 is left out, which can be one as large as 10⁻⁵⁰ of
the real part, or 10⁻²¹ beside a function that is slow. A number is shown to be exactly 0 only by
expanding it, with its functions written as powers of e, its logarithms
joined or its nested roots undone: atan ½ + atan ⅓ − π/4, which is 0, has
no decimal. A number in which a part comes to exactly 0, or to the same
number, in every working, with the rest turning on what that part is, as
1 + ln(1 + 10⁻³³⁰⁰) does and asin(1 + 10⁻⁴⁰⁰⁰), has no decimal, though the
first is 1 to every digit. Only what SymPy says of a number's sign from 2
digits of it is held to its decimals: what it says by a rule of its own
for a function is not, and nor is what it says of a number that holds an
integral, a sum or a product it left undone, or of one written with i or
with the real or the imaginary part of another: `√(acosh(0.9999999999)²)`
is minus that number in about a third of launches, which is wrong. The
decimals show the sign of `acosh(1 + 10⁻ᵏ)` to k = 125, of
`acos(1 − 10⁻ᵏ)` to 126 and of `atanh(1 − 10⁻ᵏ)` to 129, and past that
each is still taken for 0. The integral of `x^asin(10⁻²⁰⁰⁰)` is not done
in 25 s, and the sum of `e^(−Γ(−3 − 10⁻¹⁰⁰⁰)·n)` takes 10 s to say the
engine could not do it. An integral SymPy
gives in pieces of which none holds for all but single values of the names, as `∫₀¹ xᵃ dx`, says the
engine could not do it, solve refuses an equation with one in pieces in it, and ∫₀^∞ e^(−ax) dx gives
the wrong reason. What holds an integral with another name in it to its line is no proof:
an answer that is wrong only in a stretch of the name's values that no number tried is in is given as checked, and
so can one whose line has a pole between the ends for some of them be, where it is divided by what is not of the
first or the second degree and turns more than once: the names are given numbers at which that is 0 a third of the
way along, and at no other place. Where a break of the line or
of an antiderivative comes to an end, or two of them come together, they are given numbers on each side, but two such
places nearer to one another than a fifth of either may be taken for none. A point is passed over where the line is too large or too small for a double, as a
normal curve is far from its middle. An integral to a letter
of a line that is no quotient in the sines and cosines of one angle is refused where what SymPy has for it jumps, as
those of `x + 1/(2 + cos x)` and `1/(2 + cos(a·x))` are. A name at which the answer divides by 0, as that of `ln(x + a)` from −1 to 1 has
ln 0 where a is 1, is not said to be left out. Past four names, not every choice of sides of 0 is tried. An answer that
SymPy gives in more than 4,000 parts is not held, and says that it was not checked. A limit, from one side, from both or towards an infinity,
says the engine could not do it, though it has one, when its body nears it
more slowly than the power 3/16 of the distance and cannot be worked out
far nearer the target, as 1 + ⁹√(x − 2) at 2 and sin(1/x)/ln x at 0
cannot, nor sin x/ln x towards ∞; when it is an infinity that grows as
slowly as ln ln ln ln(1/x) does at 0; when SymPy
gives the wrong limit, as it does of (1 + 1/x)^(x²) towards −∞; when its
body cannot be worked out as near as 10⁻¹⁶ from the target, or as far out
as 10¹⁶ towards an infinity, as a power to an exponent past 10¹⁰⁰ cannot, so
e^(e^x) towards ∞ is refused; when it holds another name and rests on the
name's sign, as those of ln(a·x) and 1/√(a·x) at 0 do, or when its
target is not real for some number the name is
given, as that of x² at √a; and at ∞ from the right or −∞ from the left. A
body with a pole very near the target on that side may be refused too, and
so is cos(10²⁰·x) at 0. From both sides it says so as well where only one
side's limit is borne out, though the limit may be that one, as for
ln √(x²) at −1, which is 0; and where SymPy gives a side only bounds and the
body settles there, as for asin(atan(1/(2x))) at 0. A body with no limit
says the engine could not do it, and not that the limit does not exist,
when it is not shown to swing: sin(ln x) at 0 from the right and
sin(ln ln ln(1/|x|)) at 0 swing too slowly, sin(e^(1/x)) cannot be worked
out near 0, and SymPy gives (−1)ˣ towards ∞ no bounds. What holds a limit to its body's values is no
proof: with another name it tries six numbers, and does not see an answer
that rests on the name's being a whole number or 0, so a/x at 0 says the
limit does not exist, with no word that a must not be 0. A limit at a
target off the real line is not held to its body's values. A sum with a
term that has no value, as Σ 1/n² from 0 to 3, says it does not converge,
and the product of ½ to infinity gives 0. Some requests take minutes, and
hold the engine until they are cancelled: among them, solving for x an
equation with a root of x added to or multiplied by a quotient or an absolute
value, as ∛x + x/(2x + 4) = 4. A polynomial past the fourth degree whose
coefficients are not all rational has its roots only where SymPy writes them, as
those of x⁷ = √2: x⁵ + √2·x + 1 = 0 says the engine cannot solve it, and
(x + 1)¹⁵ = √2, whose roots are too long, and 1/(x + 1)⁷ = √2 give the real root
alone, and say so. A divisor that is 0 written another
way, with another name in it, is not seen to be 0: (x − a)/(a·(ln 4 − 2·ln 2)) = 0
gives `x = a`, and says only that a value that makes it divide by 0 is no solution.
An odd root of a name is not its real root inside a sum, a product or an
integral from one number to another, nor in a limit at a target off the real
line: there SymPy's principal root stands until what each comes to is read.
Factoring a result for its other forms has no
guard on its size, as expanding has, and shows no working mark. A pivot or
a determinant with a name in it is read as the name is in general, so `[[a, 1], [1, a]]` reduces to the identity,
though it does not at a = ±1. |M| of a matrix M is each entry's magnitude,
not its determinant. The operations on a large matrix of names can take
minutes, and stop at a cancel. An integral, a sum, a product or a limit
inside an expression whose value has a name in it is not worked with as
that value typed is, nor is one beside another that cannot be worked
out. A limit from the right at a limit that is ∞ says the
engine could not do it, as one at ∞ typed does. An integral, a sum, a
product or a limit that SymPy cancelled as it built the expression is
worked out all the same, and takes what it takes alone: 0 times the sum
of n¹⁰/2ⁿ took no time and takes 12 s, as 1 plus that sum does, and a
cancel ends it. Of two such with no value, the sentence is that of the
one typed first. A number put for a name inside an integral that is not a
whole number can take long though it is small: 11/2 for a in the integral
of tᵃ·sin t from 0 to 1, less itself, is not done in 20 s. With SymPy's
facts asked in one order a request takes the same time in every launch,
the long way where that is the one the order comes to: simplify of the
integral of `e^(−asin(1 + 10⁻¹⁵⁰)·x)` from 0 to ∞ takes 8 s to say the
engine could not do it, where it said 0 in 0.1 s, which was wrong, and
the eigenvalues of `[[acos(1 + 10⁻¹⁵⁰), 1], [1, 0]]` take 2.1 s. The points marked on a curve that holds a
typed whole number of more than 4,300 digits are not looked for: the engine
says it could not do it. A sum from a whole number of 5,000 digits does not
end in 10 seconds, and stops at a cancel. A power to a held number is
refused though its base is 0 or 1: `1^(4^3000000)` and `0^(4^3000000)` say
the number is too large, and so does `Γ(50000.5)`, which would take a
second. Solve of `(x − 7)·2^(1000000x) = 0` says it is too large, where
it gave 7: the check of the root makes 2 to the power 7,000,000. For
Approximate a whole power past 2,000,000 bits is held, so a difference of
two such that is 0, as `4^1200000 − 2^2400000` is, says the engine could
not do it, and 0 over it too, where Simplify, which makes both, says the
second is not defined. Two fractions each under their bound can take seconds to add:
`1.000001^100000 − 1.000001^50000` takes 7 s, and a cancel waits for the
step.
