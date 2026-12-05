classdef (Abstract) MapTab < appui.Core
    %MAPTAB 「4. Waferごとのマップ」タブ：1つの条件の計測値・推定値・残差（または Overlay 補正の3つ）を、Wafer 上・
    %   Shot を重ねて・1つの Shot で描く（表示はベクトル・X・Y の色・グリッド。「6. Shot高次補正」のマップと同じ選び方）。
    %   AlignmentEstimationApp（画面の本体）の一部。画面の部品は Controls、データ・結果は Core のプロパティに持つ。
    %   ほかのタブの関数も同じように呼べる（どれも AlignmentEstimationApp の関数になる）。

    methods
        function showMap(app, unitIndex, planLabel, methodIndex, displayMode, content, view, shotNo)
            %SHOWMAP 選んだ Wafer・学習パターン・手法の計測値・推定値・残差（content = "overlay" なら補正残差）を描く。
            %   displayMode："vector"・"X"・"Y"・"grid"、view："wafer"（Wafer 上）・"stack"（Shot を重ねる）・"shot"（1つの
            %   Shot）、shotNo：1つの Shot の番号。省略すると画面の選択のまま。
            ensureTab(app, "map");   % まだ作っていないタブなら作る（画面の操作と同じに使えるように）
            c = app.Controls;
            if nargin >= 6
                c.mapContent.Value = char(content);
            end
            if nargin >= 2
                c.mapWafer.Value = unitIndex;
                c.mapPlan.Value = char(planLabel);
                c.mapMethod.Value = methodIndex;
            end
            if nargin >= 5
                c.mapMode.Value = char(displayMode);
            end
            if nargin >= 7
                c.mapView.Value = char(view);
            end
            if nargin >= 8
                drawMap(app, shotNo);
            else
                drawMap(app);
            end
        end
    end

    methods (Access = {?appui.Core})
        % ================= 4. Waferごとのマップ =================
        function buildMapTab(app)
            grid = uigridlayout(app.Tabs.map, [6, 1], 'RowHeight', {0, 'fit', 'fit', 'fit', '1x', 'fit'}, 'Padding', 12, ...
                'RowSpacing', 8);
            buildVariableBar(app, grid, "map");   % 一括で評価した変数を選ぶ欄（一括のときだけ出す。Issue #14）
            % 「Shot の枠」は下の行、「図を画像で保存…」は下の行の右に置く（この行に置くと、狭い窓で手法・図の内容の欄が詰まるため）
            % 学習パターン・手法は決まった幅（学習パターンの名前が切れず、手法の欄が広がりすぎないように）
            controls = uigridlayout(grid, [2, 11], 'ColumnWidth', {170, app.PLAN_SELECT_WIDTH, app.METHOD_SELECT_WIDTH, ...
                '1x', 120, 110, 90, 100, 80, 70, 80}, 'Padding', 0, 'RowHeight', {'fit', 'fit'});
            arrayfun(@(column) registerResponsiveColumn(app, controls, column), [1, 2, 3, 5, 6, 7, 8, 9, 11]);
            label(controls, 'Wafer・平均', 1, 1);
            label(controls, '学習パターン', 1, 2);
            label(controls, '手法', 1, 3);
            label(controls, '図の内容', 1, 4);
            label(controls, '図', 1, 5);
            label(controls, '表示', 1, 6);
            label(controls, 'Shot', 1, 7);
            label(controls, '矢印の倍率', 1, 8);
            label(controls, '点の大きさ', 1, 9);
            label(controls, '点の形', 1, 10);
            label(controls, '共分散楕円', 1, 11);
            onChange = @(~, ~) app.drawMap();
            c.mapWafer = uidropdown(controls, 'Items', {'—'}, 'ValueChangedFcn', onChange);
            place(c.mapWafer, 2, 1);
            c.mapPlan = uidropdown(controls, 'Items', {'—'}, 'ValueChangedFcn', onChange);
            place(c.mapPlan, 2, 2);
            c.mapMethod = uidropdown(controls, 'Items', {'—'}, 'ValueChangedFcn', onChange);
            place(c.mapMethod, 2, 3);
            c.mapContent = uidropdown(controls, 'Items', {'推定', ...
                'Overlay 補正'}, 'ItemsData', {'estimate', 'overlay'}, ...
                'Tooltip', ['Overlay 補正：実測値で補正した残差、推定値で補正した残差（学習 Shot は計測値、それ以外は推定値で' ...
                '補正を求めて実際の値に当てた残差）、推定による変化（両者の差）。補正モデルは「2. 面内推定の設定」で選びます。'], ...
                'ValueChangedFcn', onChange);
            place(c.mapContent, 2, 4);
            c.mapView = uidropdown(controls, 'Items', {'Wafer 上', 'Shot を重ねる', '1つの Shot'}, ...
                'ItemsData', {'wafer', 'stack', 'shot'}, 'ValueChangedFcn', onChange, ...
                'Tooltip', ['Shot を重ねる：評価点を Shot 内の座標で1つの Shot に重ね、Mark の位置ごとの平均を濃い矢印（色の図は' ...
                '黒い枠の四角）で描きます（平均を選ぶと、その Wafer すべての Shot を重ねる）。1つの Shot：右の「Shot」で選んだ' ...
                'Shot だけを描きます。']);
            place(c.mapView, 2, 5);
            c.mapMode = uidropdown(controls, 'Items', {'ベクトル', 'X（色）', 'Y（色）', 'グリッド'}, ...
                'ItemsData', {'vector', 'X', 'Y', 'grid'}, 'ValueChangedFcn', onChange, 'Tooltip', ['グリッド：値の分だけ' ...
                'Shot の枠のグリッドを変形させて描きます（Shot ごとに点の値を内挿。3点以上で面を決められない Shot は描きません）。' ...
                '変位の倍率は「矢印の倍率」の欄（空欄なら自動）。']);
            place(c.mapMode, 2, 6);
            c.mapShot = uidropdown(controls, 'Items', {'—'}, 'ItemsData', {0}, 'Enable', 'off', 'ValueChangedFcn', onChange, ...
                'Tooltip', '「図」を「1つの Shot」にしたときに描く Shot。');
            place(c.mapShot, 2, 7);
            c.mapScale = uieditfield(controls, 'text', 'Value', '', 'Placeholder', '自動', 'ValueChangedFcn', onChange, ...
                'Tooltip', '矢印の倍率 [mm/nm]（グリッドでは変位の倍率。空欄なら、値の大きさから自動で決める）。');
            place(c.mapScale, 2, 8);
            c.mapMarkerSize = markerSizeSpinner(app, controls, onChange);
            place(c.mapMarkerSize, 2, 9);
            c.mapMarkerShape = markerShapeDropdown(controls, onChange);
            place(c.mapMarkerShape, 2, 10);
            c.mapEllipse = ellipseDropdown(controls, onChange);
            c.mapEllipse.Tooltip = ['Wafer 上の図（平均）：座標ごとの Wafer 間のばらつき。Shot を重ねる図：Mark の位置ごとの Shot 間の' ...
                'ばらつき。共分散楕円を、矢印の先に矢印と同じ倍率で描きます（色は X・Y の相関係数の絶対値 |r|）。'];
            place(c.mapEllipse, 2, 11);
            % 図に重ねるもの：Shot の枠・Scan 方向の色の Shot の枠・同心円の制約の区切りと、「ベクトルを描かない（楕円だけ）」
            % （上の行の右に置くと、手法・図の内容の欄が狭くなるため）
            extras = uigridlayout(grid, [1, 9], 'ColumnWidth', {'fit', 'fit', 'fit', 'fit', 'fit', 'fit', '1x', 'fit', 'fit'}, ...
                'Padding', 0);   % 右端は図の保存・コピー（ほかのタブと同じく図の右上）
            c.mapShotFrames = uicheckbox(extras, 'Text', 'Shot の枠', 'Value', true, 'ValueChangedFcn', onChange);
            c.mapShotNumbers = uicheckbox(extras, 'Text', 'Shot 番号', 'Value', false, 'ValueChangedFcn', onChange, ...
                'Tooltip', 'Wafer 上の図で、Shot 中心に shotNo を重ねて描きます。');
            c.mapScanFrames = uicheckbox(extras, 'Text', 'Shot の枠を Scan 方向で色分け', ...
                'ValueChangedFcn', onChange, 'Tooltip', ['Shot の枠を Scan 方向の色で描き、枠の左上に ▲（上向き）・' ...
                '▼（下向き）を付けます。Scan 方向が無い Shot は灰色の枠です。色と、Scan 方向 1・2 のどちらが上向きかは' ...
                '「2. 面内推定の設定」の表示で変えられます。']);
            c.mapRings = uicheckbox(extras, 'Text', '同心円の区切りを描く', 'ValueChangedFcn', onChange, ...
                'Tooltip', ['評価で I 最適・ランダムの同心円の制約を使ったとき、区切りの半径（Shot 中心の半径 [mm]）を' ...
                '橙の一点鎖線で描きます。']);
            c.mapEllipseOnly = ellipseOnlyCheckbox(extras, onChange);
            c.mapVariance = uicheckbox(extras, 'Text', '推定の分散を並べる（GPR）', 'Value', false, ...
                'ValueChangedFcn', onChange, 'Tooltip', ['GPR の手法で Wafer 上の図を描くとき、計測値・推定値・残差の右に、' ...
                '推定の分散（予測分散。計測のばらつきは含めない）の色の図を並べます。X（色）なら X の分散、Y（色）なら Y の' ...
                '分散、ベクトルなら X と Y の分散の和です。']);
            c.mapExtrasInfo = uilabel(extras, 'Text', '', 'FontColor', app.Palette.muted);
            c.saveMap = uibutton(extras, 'Text', '図を画像で保存…', 'ButtonPushedFcn', @(~, ~) app.onSaveMap());
            c.copyMap = uibutton(extras, 'Text', '図をコピー', 'Tooltip', app.COPY_TOOLTIP, ...
                'ButtonPushedFcn', @(source, ~) app.onCopyFigure("map", source));
            c.filterMap = buildFilterControls(app, grid, "map");
            % 図：計測値・推定値・残差（または Overlay 補正の3つ）と、推定の分散（GPR。Wafer 上の図のとき）
            c.mapPanel = uipanel(grid, 'BorderType', 'none');
            axesGrid = uigridlayout(c.mapPanel, [1, 4], 'ColumnWidth', {'1x', '1x', '1x', 0}, 'Padding', 0, ...
                'ColumnSpacing', 8);
            c.mapAxes = [uiaxes(axesGrid), uiaxes(axesGrid), uiaxes(axesGrid)];
            c.mapVarianceAxes = uiaxes(axesGrid, 'Visible', 'off');   % 推定の分散（GPR。「推定の分散を並べる」のとき）
            set([c.mapWafer, c.mapPlan, c.mapMethod, c.mapContent, c.mapView, c.mapMode, c.mapScale, c.mapMarkerSize, ...
                c.mapMarkerShape, c.mapEllipse, c.mapEllipseOnly, c.mapShotFrames, c.saveMap, c.copyMap, c.mapScanFrames, ...
                c.mapRings], 'Enable', 'off');
            c.mapInfo = uilabel(grid, 'WordWrap', 'on', 'Text', '「2. 面内推定の設定」で評価すると、ここに Wafer ごとの図が出ます。');
            app.Controls = mergeStruct(app.Controls, c);
            refreshVariableControls(app);   % 結果があとから作ったこのタブにも変数の欄を出す
        end

        function drawMap(app, shotNo)
            % 「4. Waferごとのマップ」を描く：1つの条件の 計測値・推定値・残差（または Overlay 補正の3つ）を、「図」の選択
            % （Wafer 上・Shot を重ねる・1つの Shot）と「表示」（ベクトル・X・Y・グリッド）で3つ並べる。shotNo（省略可）は
            % 1つの Shot の番号
            if isempty(app.Results) || (isImportedResults(app.Results) && isempty(app.ImportedEstimates))
                return
            end
            c = app.Controls;
            spec = resultSpec(app);
            imported = isImportedResults(app.Results);
            setModeChoices(c.mapMode, spec, false, true);
            if spec.scalar
                setChoices(c.mapContent, "推定", {'estimate'});
                c.mapEllipse.Value = 0;
            end
            content = string(c.mapContent.Value);
            overlayContent = content == "overlay";
            view = string(c.mapView.Value);
            mode = string(c.mapMode.Value);
            onWafer = view == "wafer" && mode ~= "grid";   % Shot の枠・同心円の区切り・推定の分散を重ねられる図
            rings = activeZoneEdges(app.Results.settings);
            c.mapRings.Enable = onOff(~isempty(rings) && onWafer);
            c.mapExtrasInfo.Text = ternary(isempty(rings), "（この評価では同心円の制約を使っていません）", ...
                "区切り：" + strjoin(string(rings), "・") + " mm");
            set([c.mapShotFrames, c.mapScanFrames], 'Enable', onOff(onWafer && ~imported));   % 読み込んだ推定値には Shot 中心が無い
            c.mapShotNumbers.Enable = onOff(view == "wafer" && ~imported);
            c.mapVariance.Enable = onOff(onWafer);
            c.mapEllipse.Enable = onOff(~spec.scalar && mode ~= "grid");   % 楕円は X・Y の2成分が要る
            c.mapEllipseOnly.Enable = onOff(~spec.scalar && onWafer);
            c.mapMarkerShape.Enable = onOff(onWafer);
            f = mapFields(app, c.mapWafer.Value, string(c.mapPlan.Value), c.mapMethod.Value, content);
            % 1つの Shot：今の条件の評価点のある Shot を選択肢にする
            numbers = unique(f.stack.shotNo(isfinite(f.stack.shotNo)));
            if isempty(numbers)
                setChoices(c.mapShot, "—", {0});
            else
                setChoices(c.mapShot, "Shot " + string(numbers(:)), num2cell(numbers(:)));
            end
            if nargin >= 2 && any(numbers == shotNo)
                c.mapShot.Value = shotNo;
            end
            c.mapShot.Enable = onOff(view == "shot" && ~isempty(numbers));
            if ~f.ok || ((view ~= "wafer" || mode == "grid") && isempty(f.stack.local))
                message = f.message;
                if f.ok
                    message = "⚠ Shot を重ねる図・1つの Shot・グリッドは、このセッションで評価した結果で描けます" + ...
                        "（Excel から読み込んだ推定値には Shot 内の座標が無いため）。";
                end
                c.mapInfo.Text = message;
                c.mapInfo.Tooltip = '';
                clearMapAxes(app, 1:3);
                hideVariancePanel(app);
                return
            end
            clearMapAxes(app, 1:3);   % 図の種類（Wafer 上・Shot を重ねる・グリッド）が変わっても前の凡例・カラーバーを残さない
            if mode == "grid"
                hideVariancePanel(app);
                info = f.info + "｜" + drawMapGrid(app, f, view, overlayContent);
            elseif view ~= "wafer"
                hideVariancePanel(app);
                info = f.info + "｜" + drawMapStack(app, f, view, overlayContent);
            else
                info = f.info + drawWaferPanels(app, f, overlayContent);
            end
            c.mapInfo.Text = regexprep(info, "（shotNo：[^）]*）", "");   % 学習 Shot の番号の並びは長いので、文字に乗せたときだけ出す
            c.mapInfo.Tooltip = char(info);
        end

        function note = drawWaferPanels(app, f, overlayContent)
            % Wafer 上の3つの図（ベクトル・X・Y の色）と、推定の分散（GPR）の図。note は図の下の説明に足す文
            c = app.Controls;
            spec = resultSpec(app);
            [scale, limit, magnitudes] = mapScales(app, f.values, 1 + overlayContent, overlayContent);
            ranges = repmat({[NaN, NaN]}, 1, 3);
            limits = repmat(limit, 1, 3);
            if spec.scalar
                % 計測値と推定値は同じ値の範囲（最小〜最大）、残差は 0 を中心に自分の範囲
                ranges(1:2) = {valueRange([f.values{1}(:, 1); f.values{2}(:, 1)])};
                limits(3) = absoluteLimit(f.values{3}(:, 1));
            end
            for k = 1:3
                drawMapPanel(app, c.mapAxes(k), f, k, scale(k), limits(k), magnitudes(k), f.titles(k), true, ranges{k});
            end
            note = drawVariancePanel(app, f, overlayContent);
        end

        function note = drawMapStack(app, f, view, overlayContent)
            % Shot を重ねる図（1つの Shot なら、その Shot の点だけ）：評価点を Shot 内の座標で1つの Shot に重ね、Mark の
            % 位置ごとの平均を描く（alignest.plot.shotStackMap）。矢印の倍率と色の範囲は3つの図でそろえる（Overlay 補正の
            % 推定による変化は値が小さいので、矢印の倍率は自分の値で決める）。note は図の下の説明に足す文
            c = app.Controls;
            spec = resultSpec(app);
            mode = string(c.mapMode.Value);
            if spec.scalar
                mode = "X";
            end
            rows = true(size(f.stack.local, 1), 1);
            if view == "shot"
                rows = f.stack.shotNo == c.mapShot.Value;
            end
            values = cellfun(@(v) v(rows, :), f.stack.values, 'UniformOutput', false);
            reference = values{1 + overlayContent};
            column = 1 + (mode == "Y");
            limit = absoluteLimit(reference(:, column));
            scales = repmat(mapScaleValue(app), 1, 3);
            if scales(1) <= 0
                scales(:) = stackScale(reference, f.sizeMm);
                if overlayContent
                    scales(3) = stackScale(values{3}, f.sizeMm);
                end
            end
            colorTitle = "";
            if spec.scalar
                colorTitle = spec.name + alignest.unitSuffix(spec.unit);
            end
            ellipseSigma = ternary(mode == "vector", c.mapEllipse.Value, 0);
            suffix = ternary(view == "shot", sprintf("（Shot %d）", c.mapShot.Value), "（Shot を重ねる）");
            texts = strings(1, 3);
            for k = 1:3
                range = [NaN, NaN];
                panelLimit = limit;
                if spec.scalar && k < 3
                    range = valueRange([values{1}(:, 1); values{2}(:, 1)]);
                elseif spec.scalar
                    panelLimit = absoluteLimit(values{3}(:, 1));   % 1変数の残差は 0 を中心に自分の範囲
                end
                ax = c.mapAxes(k);
                positions = alignest.plot.shotStackMap(ax, f.stack.local(rows, :), values{k}, mode=mode, ...
                    shotSizeMm=f.sizeMm, scaleMmPerNm=scales(k), colorLimit=panelLimit, colorRange=range, ...
                    colorTitle=colorTitle, titleText=insertTitleSuffix(f.titles(k), suffix), ...
                    markerSize=c.mapMarkerSize.Value, showLegend=k == 1, ellipseSigma=ellipseSigma);
                styleAxes(app, ax, app.AXES_FONT_SIZE);
                texts(k) = sprintf("%s：%d 点・Mark の位置 %d", extractBefore(f.titles(k) + "（", "（"), ...
                    nnz(any(isfinite(values{k}), 2)), height(positions));
            end
            note = ternary(view == "shot", sprintf("Shot %d", c.mapShot.Value), "Shot を重ねる") + "：" + ...
                strjoin(texts, "、") + sprintf("（矢印の倍率 %.3g mm/nm）", scales(1));
        end

        function note = drawMapGrid(app, f, view, overlayContent)
            % グリッド：値の分だけ Shot の枠のグリッドを変形させて描く（alignest.plot.shotGridMap）。値は Shot ごとに点の値を
            % 内挿する（shotValuesAt。平均の図では、Wafer をまたいで同じ Shot・同じ位置の点を平均）。Wafer 上なら各 Shot の
            % 位置に、Shot を重ねる図ならすべての Shot を1つに重ねて平均のグリッドを濃い線で描く。変位の倍率は3つの図で
            % そろえる（Overlay 補正の推定による変化は自分の値で決める）。note は図の下の説明に足す文
            c = app.Controls;
            points = table(f.stack.shotNo, f.stack.local(:, 1), f.stack.local(:, 2), ...
                'VariableNames', {'shotNo', 'localX', 'localY'});
            shots = table(f.shotNos(:), f.centers(:, 1), f.centers(:, 2), 'VariableNames', {'shotNo', 'Xc', 'Yc'});
            suffix = "（グリッド）";
            if view == "shot"
                shots = shots(shots.shotNo == c.mapShot.Value, :);
                suffix = sprintf("（グリッド・Shot %d）", c.mapShot.Value);
            elseif view == "stack"
                suffix = "（グリッド・Shot を重ねる）";
            end
            scale = mapScaleValue(app);   % 0 = 自動（1つ目の図で決めて、ほかの図もそろえる）
            texts = strings(1, 3);
            for k = 1:3
                ax = c.mapAxes(k);
                panelValues = f.stack.values{k};
                displacement = @(local) shotValuesAt(points, panelValues, shots, local);
                panelScale = scale;
                if overlayContent && k == 3 && mapScaleValue(app) <= 0
                    panelScale = 0;   % 推定による変化は値が小さいので、自分の値で倍率を決める
                end
                summary = alignest.plot.shotGridMap(ax, [shots.Xc, shots.Yc], f.sizeMm, displacement, ...
                    stack=view ~= "wafer", titleText=insertTitleSuffix(f.titles(k), suffix), ...
                    waferRadiusMm=app.Results.settings.data.waferRadiusMm, scaleMmPerNm=panelScale);
                if k == 1 && scale <= 0
                    scale = summary.scaleMmPerNm;
                end
                if k > 1
                    legend(ax, 'off');
                end
                if view == "wafer" && c.mapShotNumbers.Value
                    hold(ax, 'on');
                    alignest.plot.shotNumbers(ax, [shots.Xc, shots.Yc], shots.shotNo);
                    hold(ax, 'off');
                end
                styleAxes(app, ax, app.AXES_FONT_SIZE);
                texts(k) = sprintf("%s：%d Shot、変位の最大 %.3f nm（1 nm = %.3g mm）", ...
                    extractBefore(f.titles(k) + "（", "（"), summary.n, summary.maxNm, summary.scaleMmPerNm);
            end
            note = "グリッド（Shot ごとに点の値を内挿。3点以上で面を決められない Shot は描きません）：" + strjoin(texts, "、");
        end

        function clearMapAxes(app, indices)
            % マップの図の中身（凡例・カラーバーを含む）を消す
            for ax = app.Controls.mapAxes(indices)
                cla(ax, 'reset');
                legend(ax, 'off');
                colorbar(ax, 'off');
                ax.Visible = 'on';
            end
        end

        function hideVariancePanel(app)
            % 推定の分散（GPR）の図を消して、列を閉じる
            ax = app.Controls.mapVarianceAxes;
            cla(ax, 'reset');
            delete(ax.Colorbar);
            legend(ax, 'off');
            ax.Visible = 'off';
            ax.Parent.ColumnWidth = {'1x', '1x', '1x', 0};
        end

        function note = drawVariancePanel(app, f, overlayContent)
            % 「推定の分散を並べる（GPR）」：GPR の手法なら、4つ目の図に推定の分散を色で描く（X（色）は X、Y（色）は Y、
            % ベクトルは X と Y の和）。note は図の下の説明に足す文
            c = app.Controls;
            ax = c.mapVarianceAxes;
            axesGrid = ax.Parent;
            note = "";
            method = app.Results.methods(c.mapMethod.Value);
            hasVariance = ~isempty(f.variance) && any(isfinite(f.variance(:)));
            show = c.mapVariance.Value && ~overlayContent && method.family == "GPR" && hasVariance;
            if ~show
                hideVariancePanel(app);
                if c.mapVariance.Value && ~overlayContent
                    note = ternary(method.family == "GPR", "（推定の分散は、このセッションで評価した GPR の結果で描けます）", ...
                        "（推定の分散は GPR の手法だけです）");
                end
                return
            end
            % 列を開いてから図を作り直す（幅 0 の列にあった図は、列を開いても位置が整わないことがあるため）
            axesGrid.ColumnWidth = {'1x', '1x', '1x', '1x'};
            delete(ax);
            ax = uiaxes(axesGrid);
            ax.Layout.Row = 1;
            ax.Layout.Column = 4;
            app.Controls.mapVarianceAxes = ax;
            spec = resultSpec(app);
            mode = string(c.mapMode.Value);
            if spec.scalar
                mode = "X";
            end
            switch mode
                case "Y"
                    values = f.variance;
                    axisText = " Y";
                case "X"
                    values = f.variance;
                    axisText = " X";
                otherwise
                    values = repmat(sum(f.variance, 2), 1, 2);   % ベクトル：X と Y の分散の和
                    mode = "X";
                    axisText = " X＋Y";
            end
            if spec.scalar
                axisText = "";
            end
            column = 1 + (mode == "Y");
            finite = values(isfinite(values(:, column)), column);
            colorRange = [0, max([finite; eps])];
            unitText = alignest.unitSuffix(spec.unit, "squared");   % " [nm²]"（単位が無ければ ""）
            frame = mapFrameOptions(app, f);
            titleText = ternary(f.isGroup, "推定の分散の平均", "推定の分散") + axisText + "（GPR）";
            alignest.plot.waferMap(ax, f.points, values, mode=mode, colorRange=colorRange, ...
                colorTitle="分散" + unitText, trainPoints=f.trainPoints, titleText=titleText, ...
                waferRadiusMm=app.Results.settings.data.waferRadiusMm, markerSize=c.mapMarkerSize.Value, ...
                markerShape=c.mapMarkerShape.Value, shotCenters=frame.centers, shotSizeMm=frame.sizeMm, ...
                shotDirections=frame.directions, ringRadiiMm=frame.rings, scanStyle=scanStyle(app), ...
                numberCenters=frame.numberCenters, shotNumbers=frame.numbers);
            styleAxes(app, ax, app.AXES_FONT_SIZE);
            ax.Visible = 'on';   % 作り直した図を確実に見せる（画面を出していないときも）
            means = mean(f.variance, 1, 'omitnan');
            if spec.scalar
                note = sprintf("｜推定の分散（GPR）：平均 %.3g%s", means(1), unitText);
            else
                note = sprintf("｜推定の分散（GPR）：平均 X %.3g・Y %.3g%s（標準偏差 X %.3g・Y %.3g%s）", means(1), ...
                    means(2), unitText, sqrt(means(1)), sqrt(means(2)), alignest.unitSuffix(spec.unit, "value"));
            end
        end

        function frame = mapFrameOptions(app, f)
            % マップに重ねるもの（Shot の枠・Scan 方向の色・同心円の区切り・Shot 番号）の値（画面の選択に従う）
            c = app.Controls;
            frame = struct("centers", zeros(0, 2), "sizeMm", [NaN, NaN], "directions", zeros(0, 1), ...
                "rings", zeros(1, 0), "numberCenters", zeros(0, 2), "numbers", zeros(0, 1));
            if c.mapShotFrames.Value || c.mapScanFrames.Value
                frame.centers = f.centers;
                frame.sizeMm = f.sizeMm;
                if c.mapScanFrames.Value
                    frame.directions = f.directions;
                end
            end
            if c.mapRings.Value
                frame.rings = activeZoneEdges(app.Results.settings);
            end
            if c.mapShotNumbers.Value && isfield(f, "shotNos")
                [frame.numberCenters, frame.numbers] = deal(f.centers, f.shotNos);
            end
        end

        function drawMapPanel(app, ax, f, k, scale, limit, magnitude, titleText, showLegend, colorRange)
            % マップの1枚（mapFields の k 番目の値）を描く。Shot の枠・Scan 方向の色・同心円の区切りは画面の選択に従う。
            % colorRange（省略可）：1変数の計測値・推定値の色の範囲 [最小, 最大]（alignest.plot.waferMap）
            if nargin < 10
                colorRange = [NaN, NaN];
            end
            c = app.Controls;
            settings = app.Results.settings;
            spec = resultSpec(app);
            colorTitle = "";
            if spec.scalar
                colorTitle = spec.name + alignest.unitSuffix(spec.unit);
            end
            frame = mapFrameOptions(app, f);
            ellipseSigma = c.mapEllipse.Value * f.isGroup;
            alignest.plot.waferMap(ax, f.points, f.values{k}, mode=string(c.mapMode.Value), scaleMmPerNm=scale, ...
                colorLimit=limit, trainPoints=f.trainPoints, outlierPoints=f.outlierPoints, titleText=titleText, ...
                waferRadiusMm=settings.data.waferRadiusMm, magnitudeLimit=magnitude, arrowColor=app.ARROW_COLORS(k, :), ...
                markerSize=c.mapMarkerSize.Value, markerShape=c.mapMarkerShape.Value, shotCenters=frame.centers, ...
                shotSizeMm=frame.sizeMm, shotDirections=frame.directions, ringRadiiMm=frame.rings, covariance=f.covariance{k}, ...
                scanStyle=scanStyle(app), ellipseSigma=ellipseSigma, showArrows=~(c.mapEllipseOnly.Value && ellipseSigma > 0), ...
                showLegend=showLegend, colorRange=colorRange, colorTitle=colorTitle, numberCenters=frame.numberCenters, ...
                shotNumbers=frame.numbers);
            styleAxes(app, ax, app.AXES_FONT_SIZE);
        end

        function scale = mapScaleValue(app)
            % 「矢印の倍率」の値（空欄・数でない・0 以下なら 0 = 自動）
            [values, ok] = parseNumbers(app.Controls.mapScale.Value);
            scale = 0;
            if ok && isscalar(values) && values > 0
                scale = values;
            end
        end

        function [scale, limit, magnitudes] = mapScales(app, values, referenceIndex, separateThird)
            % 矢印の倍率（0 = 自動なら基準の値から）・色の範囲（基準の値の最大の絶対値）・矢印の色の範囲。
            % separateThird（Overlay 補正）なら、3つ目（推定による変化）は小さいので自分の値で倍率を決める
            reference = values{referenceIndex};
            scale = repmat(mapScaleValue(app), 1, 3);
            if scale(1) <= 0
                scale(:) = alignest.plot.vectorScale(reference);
                if separateThird
                    scale(3) = alignest.plot.vectorScale(values{3});
                end
            end
            limit = max(abs(reference(isfinite(reference))), [], 'all');
            if isempty(limit) || limit <= 0
                limit = 1;
            end
            magnitudes = sharedMagnitudeLimits(values{1}, values{2});
        end

        function f = mapFields(app, optionIndex, planLabel, m, content)
            % 1つの条件（Wafer・平均 × 学習パターン × 手法）のマップの値。描けないときは f.ok = false、f.message に理由。
            % f.values{1〜3}：計測値・推定値・残差（content = "overlay" なら 実測値で補正した残差・推定値で補正した残差・
            % 推定による変化）。点数 × 2 [nm]、点の座標は f.points。平均（f.isGroup）では座標ごとの Wafer 間の平均と
            % 共分散（f.covariance）。評価点の絞り込みの条件に合う点だけを入れる。f.rmse は RMSE（X・Y）の値（平均なら
            % Wafer の平均）、f.info は図の下の説明
            c = app.Controls;
            results = app.Results;
            option = c.mapWafer.UserData(optionIndex);
            method = results.methods(m);
            f = struct("ok", false, "message", "", "points", zeros(0, 2), "values", {cell(1, 3)}, ...
                "covariance", {repmat({zeros(0, 3)}, 1, 3)}, "titles", strings(1, 3), "trainPoints", zeros(0, 2), ...
                "outlierPoints", zeros(0, 2), "centers", zeros(0, 2), "sizeMm", [NaN, NaN], "directions", zeros(0, 1), ...
                "isGroup", option.isGroup, "rmse", NaN, "info", "", "variance", zeros(0, 2), "stack", struct("local", zeros(0, 2), ...
                "values", {cell(1, 3)}, "shotNo", zeros(0, 1)));
            overlayContent = string(content) == "overlay";
            if overlayContent && option.isGroup
                f.titles = ["実測値で補正した残差の平均", "推定値で補正した残差の平均", "推定による変化の平均"];
            elseif overlayContent
                f.titles = ["実測値で補正した残差", "推定値で補正した残差", "推定による変化（推定値で補正 − 実測値で補正）"];
            elseif option.isGroup
                f.titles = ["計測値の平均（評価した Shot）", "推定値の平均", "残差（計測値 − 推定値）の平均"];
            else
                f.titles = ["計測値（評価した Shot）", "推定値", "残差（計測値 − 推定値）"];
            end
            try
                if isImportedResults(results)
                    f = importedMapFields(app, f, option, string(planLabel), method, m, overlayContent);
                else
                    f = computedMapFields(app, f, option, string(planLabel), method, m, overlayContent);
                end
            catch err
                f.ok = false;
                f.message = "⚠ " + string(err.message);
            end
            if f.ok
                f.info = f.info + filterNote(app);
            end
        end

        function f = computedMapFields(app, f, option, planLabel, method, m, overlayContent)
            % このセッションで評価した結果のマップの値（推定値は評価のときの値を使い回す。alignest.compactEstimate）
            results = app.Results;
            settings = results.settings;
            plans = results.plans;
            [~, ~, filterActive] = alignest.pointFilterMask(app.ResultFilter);
            if overlayContent
                choice = alignest.overlayChoice(settings);
            end
            pointsList = cell(1, 0);
            panelValues = {cell(1, 0), cell(1, 0), cell(1, 0)};
            varianceList = cell(1, 0);   % 推定の分散（GPR の評価点。ほかの手法・Overlay 補正は NaN）
            stackParts = cell(2, 0);   % Shot を重ねる図・グリッド用：Shot 内の座標・shotNo（点ごと）
            firstUnit = [];
            skipped = 0;
            for u = option.unitIndex
                planIndex = find(string({plans.label}) == planLabel & [plans.unitIndex] == u, 1);
                if isempty(planIndex) || ~plans(planIndex).ok
                    if ~option.isGroup && isempty(planIndex)
                        f.message = "⚠ この Wafer はこの学習パターンを計算していません（途中で止めた場合など）。";
                        return
                    elseif ~option.isGroup
                        f.message = "⚠ この Wafer ではこの学習パターンを作れませんでした：" + plans(planIndex).message;
                        return
                    end
                    skipped = skipped + 1;
                    continue
                end
                try
                    out = cachedEstimate(app, u, planIndex, m);
                catch err
                    if ~option.isGroup
                        f.message = "⚠ この組み合わせでは推定できませんでした：" + string(err.message);
                        return
                    end
                    skipped = skipped + 1;
                    continue
                end
                unit = app.Data.units(u);
                marks = unit.marks;
                mask = true(numel(marks.x), 1);
                if filterActive
                    mask = alignest.unitPointFilter(unit, app.ResultFilter);
                end
                if overlayContent
                    correction = alignest.overlayCorrection(unit, out, ...
                        alignest.overlayProjector(unit, choice, settings.data.waferRadiusMm), mask);
                    usable = (marks.validX | marks.validY) & mask;
                    values = {correction.fields.residualActual, correction.fields.residualEstimated, correction.fields.change};
                else
                    measured = nan(numel(marks.x), 2);
                    estimate = nan(numel(marks.x), 2);
                    measured(out.testIndex.X, 1) = marks.measX(out.testIndex.X);
                    measured(out.testIndex.Y, 2) = marks.measY(out.testIndex.Y);
                    estimate(out.testIndex.X, 1) = out.estimate.X;
                    estimate(out.testIndex.Y, 2) = out.estimate.Y;
                    usable = any(isfinite(measured), 2) & mask;
                    values = {measured, estimate, measured - estimate};
                end
                pointsList{end + 1} = [marks.x(usable), marks.y(usable)]; %#ok<AGROW>
                for k = 1:3
                    panelValues{k}{end + 1} = values{k}(usable, :);
                end
                varianceValues = nan(numel(marks.x), 2);
                if ~overlayContent && isfield(out, "variance")
                    axisNames = ["X", "Y"];
                    for a = 1:2
                        if numel(out.variance.(axisNames(a))) == numel(out.testIndex.(axisNames(a)))
                            varianceValues(out.testIndex.(axisNames(a)), a) = out.variance.(axisNames(a));
                        end
                    end
                end
                varianceList{end + 1} = varianceValues(usable, :); %#ok<AGROW>
                stackParts(:, end + 1) = {[marks.markXmm(usable), marks.markYmm(usable)]; marks.shotNo(usable)}; %#ok<AGROW>
                if isempty(firstUnit)
                    % 学習 Shot の四角・異常値の × は最初の Wafer の位置（平均の図でも）
                    firstUnit = unit;
                    plan = plans(planIndex);
                    trainMarks = alignest.trainingMarks(unit, plan) & (marks.validX | marks.validY) & mask;
                    f.trainPoints = [marks.x(trainMarks), marks.y(trainMarks)];
                    if ~overlayContent && ~option.isGroup && isfield(out, "outlierIndex")
                        outlierIndex = out.outlierIndex(mask(out.outlierIndex));
                        f.outlierPoints = [marks.x(outlierIndex), marks.y(outlierIndex)];
                    end
                    firstOut = out;
                    firstMask = mask;
                    if overlayContent
                        firstCorrection = correction;
                    end
                end
            end
            if isempty(firstUnit)
                f.message = "⚠ この平均に使える Wafer がありません（学習パターンを作れなかった、または推定できなかった）。";
                return
            end
            if sum(cellfun(@(points) size(points, 1), pointsList)) == 0
                f.message = "⚠ 評価点の絞り込みの条件に合う点がありません（「解除」または条件を変えてください）。";
                return
            end
            shots = firstUnit.shots;
            f.centers = [shots.Xmm, shots.Ymm];
            f.shotNos = shots.shotNo;
            f.sizeMm = firstUnit.shotSizeMm;
            f.stack = struct("local", vertcat(stackParts{1, :}), "values", ...
                {cellfun(@(parts) vertcat(parts{:}), panelValues, 'UniformOutput', false)}, ...
                "shotNo", vertcat(stackParts{2, :}));
            f.directions = nan(numel(shots.Xmm), 1);
            if firstUnit.hasDirection
                f.directions = shots.direction;
            end
            table_ = results.table;
            if option.isGroup
                for k = 1:3
                    average = alignest.averageFields(pointsList, panelValues{k});
                    f.values{k} = average.mean;
                    f.covariance{k} = average.covariance;
                end
                f.points = average.points;
                f.variance = alignest.averageFields(pointsList, varianceList).mean;   % Wafer 間の推定の分散の平均
                rows = table_(ismember(table_.unitIndex, option.unitIndex) & table_.plan == planLabel & ...
                    table_.methodIndex == m, :);
                f.rmse = mean(rows.RMSE_XY, 'omitnan');
                averageNote = ternary(resultSpec(app).scalar, "座標ごとに Wafer 間で平均", ...
                    "座標ごとに Wafer 間で平均（楕円は Wafer 間のばらつき、色は X・Y の相関係数の絶対値 |r|）");
                f.info = sprintf('%s｜%s｜%s｜平均した Wafer %d 枚%s｜%s｜%s', option.label, ...
                    planLabel, method.label, numel(pointsList), ternary(skipped > 0, sprintf("（使えなかった Wafer %d 枚）", ...
                    skipped), ""), averageNote, meanRmseText(app, f.rmse));
                f = addWorstValues(app, f, rows);
                f.ok = true;
                return
            end
            f.points = pointsList{1};
            f.values = cellfun(@(values) values{1}, panelValues, 'UniformOutput', false);
            f.variance = varianceList{1};
            if overlayContent
                metrics = firstCorrection.metrics;
                f.rmse = mean(table_.RMSE_XY(table_.unitIndex == option.unitIndex & table_.planIndex == planIndex & ...
                    table_.methodIndex == m));
                f.info = sprintf(['%s｜%s｜%s｜補正モデル：%s｜|平均|+3σ [nm]：実測値で補正 X %.3f・Y %.3f、' ...
                    '推定値で補正 X %.3f・Y %.3f、推定による変化 X %.3f・Y %.3f（増加 X %+.3f・Y %+.3f）'], firstUnit.label, ...
                    planLabel, method.label, choice.description, metrics.overlayActual_X, metrics.overlayActual_Y, ...
                    metrics.overlayEstimated_X, metrics.overlayEstimated_Y, metrics.overlayChange_X, metrics.overlayChange_Y, ...
                    metrics.overlayIncrease_X, metrics.overlayIncrease_Y);
                f = addWorstValues(app, f, rowsOf(table_, option, planLabel, m));
                f.ok = true;
                return
            end
            row = table_(table_.unitIndex == option.unitIndex & table_.planIndex == planIndex & table_.methodIndex == m, :);
            metricsText = "";
            if ~isempty(row)
                f.rmse = row.RMSE_XY;
                maeText = sprintf("MAE %.3f nm", row.MAE_XY);
                if all(ismember(["MAE_X", "MAE_Y"], string(row.Properties.VariableNames)))
                    maeText = sprintf("MAE（X・Y）%.3f nm、X %.3f nm、Y %.3f nm", row.MAE_XY, row.MAE_X, row.MAE_Y);
                end
                metricsText = sprintf("RMSE（X・Y）%.3f nm、X %.3f nm、Y %.3f nm｜R² %.3f｜%s｜平均値に対する改善率 %.1f%%", ...
                    row.RMSE_XY, row.RMSE_X, row.RMSE_Y, row.R2_XY, maeText, row.improveMeanPct_XY);
                spec = alignest.valueSpec(settings.data);
                if spec.scalar
                    unitValue = alignest.unitSuffix(spec.unit, "value");
                    metricsText = sprintf("RMSE（%s）%.3f%s｜R² %.3f｜MAE %.3f%s｜平均値に対する改善率 %.1f%%", spec.name, ...
                        row.RMSE_XY, unitValue, row.R2_XY, row.MAE_XY, unitValue, row.improveMeanPct_XY);
                end
            end
            outlierText = "";
            evaluation = settings.evaluation;
            if isfield(evaluation, "excludeOutliers") && evaluation.excludeOutliers
                outlierText = sprintf("｜学習から除いた異常値 %d 点（%gσ 超、×印）", size(f.outlierPoints, 1), ...
                    evaluation.outlierSigma);
            end
            plan = plans(planIndex);
            trainText = sprintf("学習 Shot %d（shotNo：%s）", plan.nShots, strjoin(string(plan.shotNos(:).'), " "));
            if ~isempty(plan.markIndex)
                trainText = sprintf("学習 Mark %d（%s）", numel(plan.markIndex), ...
                    markShotText(firstUnit, plan, nnz(firstUnit.shots.nValidX + firstUnit.shots.nValidY > 0)));
            end
            testText = sprintf("評価点 X %d・Y %d", nnz(firstMask(firstOut.testIndex.X)), nnz(firstMask(firstOut.testIndex.Y)));
            if alignest.valueSpec(settings.data).scalar
                testText = sprintf("評価点 %d", nnz(firstMask(firstOut.testIndex.X)));
            end
            f.info = sprintf("%s｜%s｜%s｜%s｜%s%s｜%s", firstUnit.label, plan.label, method.label, trainText, testText, ...
                outlierText, metricsText);
            f = addWorstValues(app, f, rowsOf(table_, option, planLabel, m));
            f.ok = true;
        end

        function f = importedMapFields(app, f, option, planLabel, method, m, overlayContent)
            % Excel から読み込んだ推定値のマップの値（Shot 中心の座標は Excel に無いので、Shot の枠は描かない）
            results = app.Results;
            if overlayContent
                source = app.ImportedEstimates.overlayPoints;
                columns = ["residualActual", "residualEstimated", "change"];
            else
                source = app.ImportedEstimates.estimates;
                source = source(source.role == "評価" | startsWith(source.role, "学習"), :);
                columns = ["meas", "estimate", "residual"];
            end
            [~, ~, filterActive] = alignest.pointFilterMask(app.ResultFilter);
            pointsList = cell(1, 0);
            panelValues = {cell(1, 0), cell(1, 0), cell(1, 0)};
            for u = option.unitIndex
                rows = source(source.Wafer == results.unitLabels(u) & source.plan == planLabel & ...
                    source.methodId == method.id, :);
                if height(rows) == 0
                    continue
                end
                mask = true(height(rows), 1);
                if filterActive
                    % Overlay 残差のシートには半径・Scan 方向の列が無いので、座標から半径を求める（Scan 方向は無し）
                    direction = nan(height(rows), 1);
                    if any(rows.Properties.VariableNames == "direction")
                        direction = rows.direction;
                    end
                    mask = alignest.pointFilterMask(app.ResultFilter, struct("r", hypot(rows.x, rows.y), ...
                        "shotNo", rows.shotNo, "direction", direction));
                end
                train = startsWith(rows.role, "学習");
                if isempty(pointsList)
                    f.trainPoints = [rows.x(train & mask), rows.y(train & mask)];   % 平均の図でも最初の Wafer の位置
                    outlier = rows.role == "学習（異常値として除外）" & mask;
                    f.outlierPoints = [rows.x(outlier), rows.y(outlier)];
                end
                keep = mask;
                if ~overlayContent
                    keep = mask & ~train;   % 計測値・推定値・残差は評価点だけ
                end
                rows = rows(keep, :);
                pointsList{end + 1} = [rows.x, rows.y]; %#ok<AGROW>
                for k = 1:3
                    panelValues{k}{end + 1} = [rows.(columns(k) + "X"), rows.(columns(k) + "Y")];
                end
            end
            if isempty(pointsList)
                f.message = "⚠ この Wafer・学習パターン・手法の推定値は、読み込んだ推定値の Excel にありません" + ...
                    "（書き出した範囲の外）。";
                return
            end
            if sum(cellfun(@(points) size(points, 1), pointsList)) == 0
                f.message = "⚠ 評価点の絞り込みの条件に合う点がありません（「解除」または条件を変えてください）。";
                return
            end
            if option.isGroup
                for k = 1:3
                    average = alignest.averageFields(pointsList, panelValues{k});
                    f.values{k} = average.mean;
                    f.covariance{k} = average.covariance;
                end
                f.points = average.points;
                f.outlierPoints = zeros(0, 2);
            else
                f.points = pointsList{1};
                f.values = cellfun(@(values) values{1}, panelValues, 'UniformOutput', false);
            end
            rows = rowsOf(results.table, option, planLabel, m);
            f.rmse = mean(rows.RMSE_XY, 'omitnan');
            f.info = sprintf("%s｜%s｜%s｜Excel から読み込んだ推定値（Wafer %d 枚）｜%s", ...
                option.label, planLabel, method.label, numel(pointsList), meanRmseText(app, f.rmse));
            f = addWorstValues(app, f, rows);
            f.ok = true;
        end

        function text = meanRmseText(app, rmse)
            % 平均の図の説明に書く「Wafer ごとの RMSE の平均」（1変数は列の名前と単位。単位が空欄なら数だけ）
            spec = resultSpec(app);
            text = sprintf("Wafer ごとの RMSE（%s）の平均 %.3f%s", spec.name, rmse, alignest.unitSuffix(spec.unit, "value"));
        end

        function f = addWorstValues(app, f, rows)
            % マップの3枚目（残差・推定による変化）の点の大きさ |v| のワースト値と 95%値を題名に、X・Y 別の値と
            % （平均の図では）Wafer ごとの RMSE のワースト値・95%値を説明に足す（結果一覧の集計と同じ PERCENTILE.INC）
            values = f.values{3};
            spec = resultSpec(app);
            if spec.scalar
                % 1変数：残差の絶対値のワースト値・95%値
                magnitude = abs(values(:, 1));
                worst = max(magnitude, [], 'omitnan');
                if isempty(worst) || ~isfinite(worst)
                    return
                end
                unitValue = alignest.unitSuffix(spec.unit, "value");
                f.titles(3) = f.titles(3) + newline + sprintf("|残差| のワースト %.3f%s・95%%値 %.3f%s", worst, ...
                    unitValue, alignest.stats.percentile(magnitude, app.WORST_PERCENT), unitValue);
                f.info = f.info + sprintf("｜残差：ワースト値 %.3f%s、95%%値 %.3f%s", worst, unitValue, ...
                    alignest.stats.percentile(magnitude, app.WORST_PERCENT), unitValue);
                if f.isGroup && height(rows) > 0
                    f.info = f.info + sprintf("｜Wafer ごとの RMSE（%s）：ワースト値 %.3f%s、95%%値 %.3f%s", spec.name, ...
                        max(rows.RMSE_XY, [], 'omitnan'), unitValue, ...
                        alignest.stats.percentile(rows.RMSE_XY, app.WORST_PERCENT), unitValue);
                end
                return
            end
            magnitude = hypot(values(:, 1), values(:, 2));
            worst = max(magnitude, [], 'omitnan');
            if isempty(worst) || ~isfinite(worst)
                return
            end
            f.titles(3) = f.titles(3) + newline + sprintf("|v| のワースト %.2f nm・95%%値 %.2f nm", worst, ...
                alignest.stats.percentile(magnitude, app.WORST_PERCENT));
            f.info = f.info + sprintf("｜%s：ワースト値 X %.3f・Y %.3f nm、95%%値 X %.3f・Y %.3f nm", ...
                extractBefore(f.titles(3) + "（", "（"), max(abs(values(:, 1)), [], 'omitnan'), ...
                max(abs(values(:, 2)), [], 'omitnan'), alignest.stats.percentile(abs(values(:, 1)), app.WORST_PERCENT), ...
                alignest.stats.percentile(abs(values(:, 2)), app.WORST_PERCENT));
            if f.isGroup && height(rows) > 0
                f.info = f.info + sprintf("｜Wafer ごとの RMSE（X・Y）：ワースト値 %.3f nm、95%%値 %.3f nm", ...
                    max(rows.RMSE_XY, [], 'omitnan'), alignest.stats.percentile(rows.RMSE_XY, app.WORST_PERCENT));
            end
        end

        function out = cachedEstimate(app, u, planIndex, m)
            % 推定結果を使い回す（マップ・散布図・推定値の書き出しで共通のキー）
            key = sprintf('%d|%d|%d', u, planIndex, m);
            if isKey(app.MapCache, key)
                out = app.MapCache(key);
                return
            end
            restore = busyPointer(app);   % 画面を出していないときは描き直さない
            plan = app.Results.plans(planIndex);
            out = alignest.estimateWafer(app.Data.units(u), plan, app.Results.methods(m), app.Results.settings);
            app.MapCache(key) = out;
        end

        function units = mapUnits(app)
            % マップの「Wafer・平均」の選択肢を作る Wafer の並び（読み込んだ結果では、結果の表の Wafer・LotID・EqpId・Operation）
            if ~isImportedResults(app.Results)
                units = app.Data.units;
                return
            end
            results = app.Results;
            units = struct("label", {}, "lotId", {}, "eqpId", {}, "operation", {});
            for u = 1:numel(results.unitLabels)
                row = find(results.table.unitIndex == u, 1);
                units(u) = struct("label", results.unitLabels(u), "lotId", results.table.LotID(row), ...
                    "eqpId", results.table.EqpId(row), "operation", results.table.Operation(row));
            end
        end

        function onSaveMap(app)
            saveFigureWithDialog(app, "map", 'wafer_map.png');
        end
    end
end

% ================= このファイルだけで使う小さな関数 =================
function limits = sharedMagnitudeLimits(first, second)
% 矢印の色（長さ）の上限：はじめの2つの図（計測値と推定値、または2つの補正残差）はそろえて比べられるようにし、
% 3つ目（残差・推定による変化）は値が小さいので自分の最大（0 = 自動）にする
magnitude = [hypot(first(:, 1), first(:, 2)); hypot(second(:, 1), second(:, 2))];
top = max(magnitude(isfinite(magnitude)), [], 'all');
if isempty(top)
    top = 0;
end
limits = [top, top, 0];
end

function rows = rowsOf(table_, option, planLabel, methodIndex)
% マップの条件（Wafer・平均 × 学習パターン × 手法）の、結果の表の行
rows = table_(ismember(table_.unitIndex, option.unitIndex) & table_.plan == planLabel & ...
    table_.methodIndex == methodIndex, :);
end

function limit = absoluteLimit(values)
% 0 を中心にした色の範囲 ±limit（残差など）
limit = max(abs(values(isfinite(values))), [], 'all');
if isempty(limit) || limit <= 0
    limit = 1;
end
end

function scale = stackScale(values, shotSizeMm)
% Shot を重ねる図の矢印の倍率：Shot の短い辺の 18% の矢印が、値の大きさの95%点になる倍率（図をまたいで共通）
scale = alignest.plot.vectorScale(values) * min(shotSizeMm) * 0.18 / 12;
end

function titleText = insertTitleSuffix(titleText, suffix)
% 題名の1行目の後ろに図の種類（「（Shot を重ねる）」など）を足す（2行目のワースト値などはそのまま）
parts = split(string(titleText), newline);
parts(1) = parts(1) + suffix;
titleText = strjoin(parts, newline);
end
