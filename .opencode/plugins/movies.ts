import { Plugin } from "@opencode/plugin"
import mariadb from 'mariadb'

export default Plugin.define({
    id: "movies",

    async setup(ctx) {
        await ctx.tool.transform((editor) => {
            editor.add({
                name: "search-by-name",
                description: "Search films by name. Name can be exactly or partial.",
                input: {
                    type: "object",
                    properties: {
                        name: {
                            type: "string",
                            description: "Name of the film. Name can be exactly or partial.",
                        }
                    },
                    required: ["name"],
                    additionalProperties: false,
                },

                async execute(input) {
                    const { name } = input as { name: string }

                    // Connexió a MariaDB utilitzant variables d'entorn del projecte
                    // i el nom del servei Docker Compose per a la xarxa interna.
                    const conn = await mariadb.createConnection({
                        host: 'mariadb',
                        port: 3306,
                        user: process.env.MARIADB_USER || 'videoteca',
                        password: process.env.MARIADB_PASSWORD || 'videoteca_dev',
                        database: process.env.MARIADB_DATABASE || 'videoteca',
                    });

                    try {
                        const rows = await conn.query<{
                            id: number;
                            titulo: string;
                            anio_estreno: number | null;
                            duracion_minutos: number | null;
                            genero_id: number;
                        }[]>(
                            'SELECT id, titulo, anio_estreno, duracion_minutos, genero_id FROM pelicula WHERE titulo LIKE ? ORDER BY id',
                            [`%${name}%`],
                        );
                        return {
                            content: rows.length
                                ? JSON.stringify(rows, null, 2)
                                : `No s'ha trobat cap pel·lícula amb el nom '${name}'.`,
                        }
                    } finally {
                        await conn.end();
                    }
                },
            })
        })
    },
})