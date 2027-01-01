#include "RoundTripCheck.h"

#include "Constants.h"
#include "Entity.h"
#include "IniWriter.h"
#include "PresetMan.h"
#include "Reader.h"

#include <algorithm>
#include <iostream>
#include <iterator>
#include <list>
#include <map>
#include <memory>
#include <set>
#include <sstream>

using namespace RTE;

namespace {
	/// Writes an Entity that has no preset to be written against, which writes everything that a new object of its class doesn't already have.
	std::string WriteText(const Entity& entity) {
		auto stream = std::make_unique<std::ostringstream>();
		const std::ostringstream* text = stream.get();
		IniWriter writer(std::move(stream));
		writer << entity;
		return text->str();
	}

	/// Gets the lines that only one of two texts has, without their indentation.
	std::multiset<std::string> DifferingLines(const std::string& before, const std::string& after) {
		auto linesOf = [](const std::string& text) {
			std::multiset<std::string> lines;
			std::istringstream stream(text);
			for (std::string line; std::getline(stream, line);) {
				const size_t start = line.find_first_not_of('\t');
				lines.insert(start == std::string::npos ? "" : line.substr(start));
			}
			return lines;
		};
		const std::multiset<std::string> linesBefore = linesOf(before);
		const std::multiset<std::string> linesAfter = linesOf(after);
		std::multiset<std::string> differing;
		std::set_difference(linesBefore.begin(), linesBefore.end(), linesAfter.begin(), linesAfter.end(), std::inserter(differing, differing.end()));
		std::multiset<std::string> gained;
		std::set_difference(linesAfter.begin(), linesAfter.end(), linesBefore.begin(), linesBefore.end(), std::inserter(gained, gained.end()));
		std::multiset<std::string> result;
		for (const std::string& line: differing) {
			result.insert("lost   " + line);
		}
		for (const std::string& line: gained) {
			result.insert("gained " + line);
		}
		return result;
	}
} // namespace

bool RoundTripCheck::Run() {
	const std::string unnamed = "Round Trip Check";
	// Each difference is only printed for the first preset of a class that has it, as most are shared by all of them.
	std::map<std::string, std::set<std::string>> reported;
	int checkedCount = 0;

	auto report = [&](const std::string& step, const Entity& preset, const std::string& before, const std::string& after) {
		for (const std::string& line: DifferingLines(before, after)) {
			if (reported[step + " " + preset.GetClassName()].insert(line.substr(0, line.find('='))).second) {
				std::cerr << step << " " << preset.GetClassName() << " \"" << preset.GetModuleAndPresetName() << "\" " << line << std::endl;
			}
		}
	};

	for (const std::string& className: Entity::ClassInfo::GetClassNames()) {
		std::list<Entity*> presets;
		g_PresetMan.GetAllOfType(presets, className);
		for (const Entity* preset: presets) {
			if (preset->GetClassName() != className) {
				continue;
			}
			// Named as no preset is, none of these are written as a CopyOf one.
			std::unique_ptr<Entity> copy(preset->Clone());
			std::unique_ptr<Entity> copyOfCopy(copy->Clone());
			copy->SetPresetName(unnamed);
			copyOfCopy->SetPresetName(unnamed);
			const std::string text = WriteText(*copy);
			report("copying", *preset, text, WriteText(*copyOfCopy));

			Reader reader(std::make_unique<std::istringstream>(text), g_PresetMan.GetFullModulePath(c_UserScriptedSavesModuleName) + "/RoundTripCheck.ini", true, nullptr, true);
			reader.SetRegistersPresets(false);
			std::string readClassName;
			reader >> readClassName;
			std::unique_ptr<Entity> readBack(preset->GetClass().NewInstance());
			readBack->Create(reader, false);
			report("reading", *preset, text, WriteText(*readBack));
			++checkedCount;
		}
	}

	std::cerr << "Round trip check: " << checkedCount << " presets, " << reported.size() << " classes changed." << std::endl;
	return reported.empty();
}
