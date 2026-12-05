classdef TestRotationLotCountSplit < matlab.unittest.TestCase
    % 日時が交差し、Wafer 数の異なる Lot を分割するときの確認。

    methods (TestClassSetup)
        function addAppPath(testCase)
            root = fileparts(fileparts(mfilename('fullpath')));
            testCase.applyFixture(matlab.unittest.fixtures.PathFixture(root));
        end
    end

    methods (Test)
        function lotCountKeepsAllWafersInEachLot(testCase)
            wafers = unevenLots();
            first = alignest.designValidationSplit(wafers, order="input", kind="lotCount", value=1);
            testCase.verifyEqual(first.designIndex, [5; 3]);
            testCase.verifyEqual(first.options.order, "dateTime");
            testCase.verifyEqual(first.warning, "");

            firstTwo = alignest.designValidationSplit(wafers, order="lot", kind="lotCount", value=2);
            testCase.verifyEqual(firstTwo.designIndex, [5; 7; 8; 3; 1; 6]);
            testCase.verifyEqual(firstTwo.validationIndex, [9; 4; 2]);
            testCase.verifyEmpty(intersect(firstTwo.table.LotID(firstTwo.table.("役割") == "設計"), ...
                firstTwo.table.LotID(firstTwo.table.("役割") == "検証")));
            testCase.verifyEqual(firstTwo.designText, ...
                "設計用 6 枚（期間 2026/11/01 09:00〜2026/11/09 09:00、Lot A・Z）・2 Lot");
            testCase.verifyEqual(firstTwo.validationText, ...
                "検証用 3 枚（期間 2026/11/03 09:00〜2026/11/07 09:00、Lot C）・1 Lot");
        end

        function arbitraryRatiosWarnIfALotIsSplit(testCase)
            wafers = unevenLots();
            low = alignest.designValidationSplit(wafers, kind="ratio", value=0.3);
            high = alignest.designValidationSplit(wafers, kind="ratio", value=0.7);
            testCase.verifyEqual(low.designIndex, [5; 7; 9]);
            testCase.verifyEqual(high.designIndex, [5; 7; 9; 8; 4; 3]);
            testCase.verifyTrue(contains(low.warning, "同じ Lot"));
            testCase.verifyTrue(contains(high.description, "「Lot 数」"));

            separated = makeWafers(["A", "A", "B", "B"], [1, 2, 3, 4]);
            half = alignest.designValidationSplit(separated);
            testCase.verifyEqual(half.designIndex, [1; 2]);
            testCase.verifyEqual(half.warning, "");
        end

        function chronologicalLotCountNeedsLotIdAndDate(testCase)
            wafers = unevenLots();
            missingLot = wafers;
            missingLot(1).lot = " ";
            testCase.verifyError(@() alignest.designValidationSplit(missingLot, kind="lotCount", value=2), ...
                'alignest:designSplit');
            missingDate = wafers;
            missingDate(1).dateTime = "";
            testCase.verifyError(@() alignest.designValidationSplit(missingDate, kind="lotCount", value=2), ...
                'alignest:designSplit');
        end

        function validatesLotCountAndMinimumWafersInBothGroups(testCase)
            noDesignPair = makeWafers(["A", "B", "B", "C", "C"], 1:5);
            noValidationPair = makeWafers(["A", "A", "B", "B", "C"], 1:5);
            testCase.verifyError(@() alignest.designValidationSplit(noDesignPair, kind="lotCount", value=1), ...
                'alignest:designSplit');
            testCase.verifyError(@() alignest.designValidationSplit(noValidationPair, kind="lotCount", value=2), ...
                'alignest:designSplit');
            testCase.verifyError(@() alignest.designValidationSplit(unevenLots(), kind="lotCount", value=3), ...
                'alignest:designSplit');
            testCase.verifyError(@() alignest.designValidationSplit(unevenLots(), kind="lotCount", value=1.5), ...
                'alignest:designSplit');
        end
    end
end

function wafers = unevenLots()
% A が最も古く、その後に Z、C の順。A と Z、C の期間が重なっている。
wafers = makeWafers(["Z", "C", "A", "C", "A", "Z", "Z", "Z", "C"], [8, 7, 6, 5, 1, 9, 2, 4, 3]);
end

function wafers = makeWafers(lots, days)
wafers = struct("label", cellstr("W" + (1:numel(lots)).'), "lot", cellstr(lots(:)), ...
    "dateTime", cellstr(compose("2026/11/%02d 09:00:00", days(:))));
end
