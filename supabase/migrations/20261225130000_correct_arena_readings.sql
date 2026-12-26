-- Three words of the arena were shown with a wrong or unusual reading.
UPDATE private.arena_terms SET label = '防衛者 (ぼうえいしゃ)'
WHERE language = 'ja' AND label = '防衛者 (ほうえいしゃ)';
UPDATE private.arena_terms SET label = '文字 (もじ)'
WHERE language = 'ja' AND label = '文字 (もんじ)';
UPDATE private.arena_terms SET label = '下载 (xiàzài)'
WHERE language = 'zh' AND label = '下载 (xiàzǎi)';
