function text = helpReference(hasHelp, text)
% 説明文の「式は「ヘルプ」。」などの一言。ヘルプは Pro 版だけなので、ヘルプの無い版（hasHelp = false）では空にする
% （文字ベクトルなら ''、string なら ""。前後の文につなげて使う）
if hasHelp
    return
end
if isstring(text)
    text = "";
else
    text = '';
end
end
