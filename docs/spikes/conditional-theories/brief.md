# Propose conditions for a theory explorer

Use the observation table alone. Two register implementations start at the
same event and receive a new event. For each output column, propose when
the two results agree. Seek conditions that are necessary AND sufficient.
A condition excluding all inputs is useless. The checker handles exceptions.

Return four plain lines, no explanation. First line gives one to four
potentially useful atomic comparisons separated by spaces. The following
three lines each give a single guess, in order for the rank, payload and
accepted columns.

An atom is a pair of distinct input fields in the order below, joined
without spaces by one of `=`, `!=`, `<`, `>`. A guess is `always`, `never`,
one atom or two distinct atoms joined by `|` or `&`. Put the atoms in
order by field pair, then operator, using the ordering given here.
Only comparisons of inputs are allowed.

Input field order is oldRank, oldValue, rank, value.
Rows give four inputs, then A's rank, payload, accepted (0 or 1),
then B's rank, payload, accepted (0 or 1).
