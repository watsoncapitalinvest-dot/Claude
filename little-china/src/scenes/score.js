export class ScoreScene { constructor(g, stage) { this.name = 'score'; this.g = g; this.door = stage.door; } update() { this.g.toMap(this.door); } render() {} }
