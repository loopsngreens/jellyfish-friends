/// The renderer and the offline catalog builder use the same edge allowance.
double gridStep(double span, int occupied) => span / (occupied + .55);
