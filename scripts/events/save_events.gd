extends Node
## События жизненного цикла сохранения.
## Источники излучают запросы (save_requested / delete_requested),
## SaveFlow — единственный исполнитель, остальные только слушают факты
## (loaded / saved / deleted — например, для иконки сохранения в UI).

## SaveFlow загрузил сейв при старте. null = чистый старт без сохранения.
signal loaded(save_data: SaveData)

## Кто-то просит сохранить текущее состояние игры.
signal save_requested()

## Сохранение выполнено.
signal saved()

## Кто-то просит удалить сохранение (смерть игрока и т.п.).
signal delete_requested()

## Сохранение удалено.
signal deleted()
