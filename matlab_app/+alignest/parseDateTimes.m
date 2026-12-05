function times = parseDateTimes(text)
%PARSEDATETIMES 日時の文字を読む（よく使う形を順に試す。読めなければ NaT）。
%   times = alignest.parseDateTimes(text)
%   「8. 計測Mapローテ」の Wafer の並び（alignest.waferOrder）と、設計用・検証用の境の日時（alignest.designValidationSplit）で使う。
arguments
    text string
end
FORMATS = ["yyyy/MM/dd HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy/MM/dd HH:mm", "yyyy-MM-dd HH:mm", ...
    "yyyy-MM-dd'T'HH:mm:ss", "yyyy/MM/dd", "yyyy-MM-dd"];
text = strtrim(reshape(text, [], 1));
text(ismissing(text)) = "";
times = NaT(numel(text), 1);
for format = FORMATS
    missing_ = isnat(times) & strlength(text) > 0;
    if ~any(missing_)
        break
    end
    try
        parsed = datetime(text(missing_), 'InputFormat', format);
        times(missing_) = parsed;
    catch
        % この形では読めない文字がある（1つずつ試して、読めるものだけ入れる）
        index = find(missing_);
        for k = reshape(index, 1, [])
            try
                times(k) = datetime(text(k), 'InputFormat', format);
            catch
                % この形では読めない（次の形を試す）
            end
        end
    end
end
end
