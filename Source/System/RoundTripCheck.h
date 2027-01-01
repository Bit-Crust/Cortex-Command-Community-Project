#pragma once

namespace RTE {

	/// Checks that no property is forgotten by a class's Create from a reference, ReadProperty or WriteTo, for -check-round-trip. It needs the data modules loaded.
	namespace RoundTripCheck {

		/// Copies every loaded preset, and writes and reads each copy back, printing every line of what's written that either of those changes.
		/// @return Whether everything came back as it was.
		bool Run();
	} // namespace RoundTripCheck
} // namespace RTE
